# System Architecture

## Overview

The Intelligent Document Processing Pipeline is a production-grade system that automates document intake, AI-powered classification, and structured data extraction with human-in-the-loop oversight.

## High-Level Architecture
```
┌─────────────────────────────────────────────────────────────┐
│                    WORKFLOW 1: INGESTION                    │
└─────────────────────────────────────────────────────────────┘
                            │
                    External API Upload
                            │
                            ↓
                    ┌───────────────┐
                    │   Webhook     │
                    │   Endpoint    │
                    └───────┬───────┘
                            │
                            ↓
                ┌───────────────────────┐
                │  Extract Metadata     │
                │  + Content Hash       │
                └───────────┬───────────┘
                            │
                            ↓
                ┌───────────────────────┐
                │  Duplicate Check      │
                │  (Supabase Query)     │
                └───────────┬───────────┘
                            │
                    ┌───────┴───────┐
                    │               │
                Duplicate        New File
                    │               │
                    ↓               ↓
            Return 409      Upload to Storage
                            (Supabase Storage)
                                    │
                                    ↓
                            Create DB Record
                            (status: pending)
                                    │
                                    ↓
                            Return 200 Success

┌─────────────────────────────────────────────────────────────┐
│                 WORKFLOW 2: AI PROCESSING                   │
└─────────────────────────────────────────────────────────────┘
                            │
                    Schedule Trigger
                    (Every 5 minutes)
                            │
                            ↓
                ┌───────────────────────┐
                │  Get Pending Docs     │
                │  (status='pending')   │
                └───────────┬───────────┘
                            │
                            ↓
                ┌───────────────────────┐
                │  Fetch from Storage   │
                │  (HTTP Request)       │
                └───────────┬───────────┘
                            │
                            ↓
                ┌───────────────────────┐
                │  Extract Content      │
                │  (Binary → Text)      │
                └───────────┬───────────┘
                            │
                            ↓
                ┌───────────────────────┐
                │   Groq AI Classify    │
                │   (llama-3.3-70b)     │
                └───────────┬───────────┘
                            │
                            ↓
                ┌───────────────────────┐
                │  Parse AI Response    │
                │  (Extract JSON)       │
                └───────────┬───────────┘
                            │
                            ↓
            ┌───────────────────────────────┐
            │   Confidence-Based Switch     │
            └───────────────────────────────┘
                    │           │           │
            ≥0.8    │   0.5-0.8 │   <0.5    │
                    │           │           │
        ┌───────────┘           │           └───────────┐
        │                       │                       │
        ↓                       ↓                       ↓
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│ High         │      │ Medium       │      │ Low          │
│ Confidence   │      │ Confidence   │      │ Confidence   │
└──────┬───────┘      └──────┬───────┘      └──────┬───────┘
       │                     │                     │
       ↓                     ↓                     ↓
Update: processed    Update: needs_review  Update: manual_review
       │                     │                     │
       ↓                     ↓                     ↓
Type Router          Add to Queue          Add to Queue
       │             (normal priority)     (high priority)
       │
       ↓
┌─────────────────────┐
│  Document Type      │
│  Switch             │
└─────────────────────┘
   │      │      │
Invoice Contract Receipt
   │      │      │
   ↓      ↓      ↓
Parse  Parse  Parse
Data   Data   Data
   │      │      │
   ↓      ↓      ↓
Insert Insert Insert
to     to     to
invoices contracts receipts
table   table   table
```

## Component Details

### 1. Document Ingestion Layer

**Purpose**: Receive, deduplicate, and store incoming documents.

**Components**:
- **Webhook Endpoint**: RESTful API for document upload
- **Hash Generator**: Content-based file hashing for duplicate detection
- **Storage Layer**: Supabase Storage for file persistence
- **Database Registry**: Documents table for metadata tracking

**Key Decisions**:
- Content-based hashing (not timestamp) ensures consistent duplicate detection
- Webhook responds immediately (synchronous) for API reliability
- File path includes hash to prevent naming conflicts

---

### 2. AI Classification Engine

**Purpose**: Analyze documents and classify by type with confidence scoring.

**Components**:
- **File Retrieval**: HTTP client to fetch from Supabase Storage
- **Content Extraction**: Binary to text conversion
- **LLM Integration**: Groq API (llama-3.3-70b-versatile)
- **Response Parser**: JSON extraction and validation

**Key Decisions**:
- Separate extraction from validation (not naive LLM → JSON)
- Truncate content to 10KB for API efficiency
- Structured prompts with explicit JSON schema requirements

**AI Prompt Structure**:
```javascript
{
  "system": "You are a document classifier. Respond ONLY with valid JSON.",
  "user": "Classify this document and extract key information...",
  "output_schema": {
    "document_type": "invoice|contract|receipt|unknown",
    "confidence": 0.0-1.0,
    "extracted_data": {...},
    "summary": "..."
  }
}
```

---

### 3. Confidence-Based Routing

**Purpose**: Route documents based on classification certainty.

**Routing Logic**:

| Confidence | Status | Action | Queue Priority |
|-----------|--------|--------|----------------|
| ≥ 0.8 | `processed` | Auto-extract data | None (skip queue) |
| 0.5-0.8 | `needs_review` | Flag for review | Normal |
| < 0.5 | `manual_review` | Require human review | High |

**Key Decisions**:
- High-confidence documents bypass human review (efficiency)
- Medium-confidence flagged but not blocked (throughput)
- Low-confidence gets priority review (accuracy)

**Benefits**:
- Keeps HITL queue small and predictable
- Prevents queue from becoming default path
- Balances automation with accuracy

---

### 4. Type-Specific Extraction

**Purpose**: Extract structured data based on document type.

**Extraction Pipelines**:

#### Invoice Pipeline
```javascript
Input: AI extracted_data
Process:
  - Parse vendor information
  - Extract amounts (subtotal, VAT, total)
  - Validate VAT calculations (tolerance: €1)
  - Validate totals (subtotal + VAT = total)
  - Flag validation errors
Output: Structured invoice record
```

**Validation Rules**:
- VAT calculation: `subtotal × vat_rate ≈ vat_amount` (±€1)
- Total calculation: `subtotal + vat_amount = total` (±€1)
- Required fields: vendor_name, total_amount

#### Contract Pipeline
```javascript
Input: AI extracted_data
Process:
  - Parse party information
  - Extract dates (start, end)
  - Validate date ranges (end > start)
  - Calculate days until expiry
  - Determine contract status
Output: Structured contract record
```

**Validation Rules**:
- Date logic: `end_date > start_date`
- Status: active|expiring_soon|expired
- Required fields: party_a, party_b, start_date

#### Receipt Pipeline
```javascript
Input: AI extracted_data
Process:
  - Parse merchant information
  - Extract payment details
  - Validate totals (subtotal + tax - discount)
  - Categorize transaction
Output: Structured receipt record
```

**Validation Rules**:
- Total calculation: `subtotal + tax - discount = total` (±€0.50)
- Required fields: merchant_name, total_amount, transaction_date

---

### 5. Database Schema Design

**Tables**:

#### documents (Master Registry)
```sql
id, filename, file_path, document_type, 
status, confidence_score, file_hash, 
upload_date, processed_date
```
**Purpose**: Central registry for all documents

#### invoices (Invoice-Specific Data)
```sql
id, document_id, vendor_name, invoice_number,
total_amount, vat_amount, invoice_date, ...
```
**Purpose**: Queryable invoice data with validation tracking

#### contracts (Contract-Specific Data)
```sql
id, document_id, party_a, party_b,
start_date, end_date, contract_value, ...
```
**Purpose**: Contract tracking with expiry monitoring

#### receipts (Receipt-Specific Data)
```sql
id, document_id, merchant_name,
transaction_date, total_amount, category, ...
```
**Purpose**: Expense tracking and categorization

#### validation_queue (Review Queue)
```sql
id, document_id, reason, priority,
resolved, created_at, resolved_at
```
**Purpose**: Human-in-the-loop workflow management

**Key Design Decisions**:
- Foreign keys link type tables to documents (referential integrity)
- JSONB fields for flexible nested data (line_items, terms)
- Indexes on frequently queried fields (vendor, dates, status)
- Nullable optional fields (graceful degradation)

---

## Data Flow Example

**Scenario**: Upload invoice PDF
```
1. POST /webhook/upload-document (file: invoice.pdf)
   ↓
2. Generate hash: "a1b2c3_invoice.pdf"
   ↓
3. Check duplicates: SELECT WHERE file_hash = 'a1b2c3...'
   ↓
4. Upload to Storage: documents/a1b2c3_invoice.pdf
   ↓
5. Insert to DB: {status: 'pending', file_path: '...'}
   ↓
6. Return 200: {"success": true, "status": "queued"}

[5 minutes later - Schedule triggers]

7. Get pending: SELECT WHERE status='pending'
   ↓
8. Fetch file: GET /storage/v1/object/documents/a1b2c3...
   ↓
9. Extract text: Binary → UTF-8 text
   ↓
10. AI Classify: Groq API call
    Response: {
      "document_type": "invoice",
      "confidence": 0.95,
      "extracted_data": {
        "vendor": "ACME Corp",
        "total": 1984,
        "vat": 384
      }
    }
   ↓
11. Parse response: Extract JSON
   ↓
12. Switch: confidence (0.95) ≥ 0.8 → High Confidence
   ↓
13. Update documents: status='processed'
   ↓
14. Type Router: document_type='invoice' → Invoice Pipeline
   ↓
15. Parse Invoice Data:
    - vendor_name: "ACME Corp"
    - total_amount: 1984
    - vat_amount: 384
    - Validate: 1984 - 384 = 1600 (subtotal calculated)
    - validated: true
   ↓
16. INSERT INTO invoices (document_id, vendor_name, total_amount, ...)
   ↓
17. Done! Queryable: SELECT * FROM invoices WHERE vendor='ACME Corp'
```

---

## Scaling Considerations

### Performance
- **Batch processing**: Limit 10 documents per run (configurable)
- **Schedule frequency**: 5 minutes (adjustable for load)
- **Parallel processing**: n8n automatically handles item-level parallelism
- **API rate limits**: Groq free tier (consider paid for production)

### Reliability
- **Error handling**: Try-catch in all code nodes
- **Data persistence**: "Always Output Data" enabled
- **Validation tracking**: validation_errors field for debugging
- **Audit trail**: Complete status tracking in documents table

### Extensibility
- **New document types**: Add new branch to Type Router switch
- **New fields**: Extend extraction code + database schema
- **Custom validations**: Add rules to parse code nodes
- **External integrations**: Add nodes after extraction (email, CRM, etc.)

---

## Security Considerations

### API Keys
- Stored in n8n credentials (encrypted)
- Never committed to version control
- Separate credentials for dev/prod

### Data Privacy
- Files stored in private Supabase bucket
- Service role key for storage access (not exposed)
- Row-level security policies (Supabase)

### Webhook Security
- Consider adding authentication (API key header)
- Rate limiting at infrastructure level
- Input validation before processing

---

## Monitoring & Observability

### Key Metrics
- **Documents processed per day**: COUNT(*) FROM documents WHERE processed_date > ...
- **Average confidence score**: AVG(confidence_score) FROM documents
- **Queue size**: COUNT(*) FROM validation_queue WHERE resolved=false
- **Processing time**: processed_date - upload_date

### Health Checks
- Workflow execution status (n8n dashboard)
- Supabase database connectivity
- Groq API availability
- Storage bucket accessibility

---

## Future Enhancements

### Potential Additions
1. **Real-time notifications**: Email/Slack alerts for high-priority queue items
2. **OCR integration**: Handle scanned documents (Tesseract, AWS Textract)
3. **Multi-language support**: Detect and handle non-English documents
4. **Bulk upload**: API endpoint for batch uploads
5. **Web dashboard**: React frontend for queue management
6. **Analytics**: Power BI/Metabase dashboards for insights
7. **Auto-learning**: Feedback loop to improve AI prompts

### Enterprise Features
1. **Multi-tenancy**: Organization-level isolation
2. **Role-based access**: Reviewer/admin/viewer roles
3. **Approval workflows**: Multi-step review process
4. **SLA tracking**: Processing time guarantees
5. **Compliance**: GDPR, SOC2 audit trails

---

## Technology Choices Rationale

### Why n8n?
- Visual workflow builder (low-code)
- Self-hosted option (data privacy)
- Extensible with code nodes
- Active community & documentation

### Why Groq?
- Fast inference (low latency)
- Free tier for development
- Strong open-source model (llama-3.3-70b)
- Good structured output support

### Why Supabase?
- PostgreSQL (mature, reliable)
- Built-in storage (single platform)
- Real-time capabilities (future use)
- Generous free tier

### Why Separate Validation?
- LLMs hallucinate - need deterministic checks
- Business logic changes (VAT rates, rules)
- Debugging (know if issue is AI or validation)
- Compliance (explainable decisions)

---

## References

- [n8n Documentation](https://docs.n8n.io)
- [Groq API Reference](https://console.groq.com/docs)
- [Supabase Docs](https://supabase.com/docs)
- [Intelligent Document Processing Best Practices](https://www.kudra.ai)