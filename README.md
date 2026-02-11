# Intelligent Document Processing Pipeline

Production-grade document processing system using n8n, Groq AI, and Supabase.

![Architecture Diagram](docs/images/full-architecture.png)

## 🎯 Overview

Automated document ingestion, AI classification, and type-specific data extraction pipeline with confidence-based routing and human-in-the-loop review.

## ✨ Features

- **Automated Processing**: Schedule-based document polling (every 5 minutes)
- **AI Classification**: Groq LLM-powered document type detection
- **Confidence Routing**: 3-tier routing (High/Medium/Low confidence)
- **Type-Specific Extraction**: Dedicated pipelines for invoices, contracts, receipts
- **Human-in-the-Loop**: Review queue for uncertain classifications
- **Structured Data**: Type-specific database tables for queryable data
- **Duplicate Detection**: Content-based file hashing
- **Cloud Storage**: Supabase Storage integration
- **Full Audit Trail**: Complete tracking of processing status

## 🏗️ Architecture

### Workflow 1: Document Ingestion
```
File Upload (API) → Duplicate Check → Storage → Database → API Response
```

### Workflow 2: AI Document Classifier
```
Schedule → Fetch Pending → AI Classify → Confidence Router
    ├─ High (≥0.8) → Type Router → Extract & Insert
    ├─ Medium (0.5-0.8) → Review Queue (normal priority)
    └─ Low (<0.5) → Review Queue (high priority)
```

## 🛠️ Tech Stack

- **Orchestration**: n8n (self-hosted)
- **AI/LLM**: Groq API (llama-3.3-70b-versatile)
- **Database**: Supabase (PostgreSQL)
- **Storage**: Supabase Storage
- **Language**: JavaScript (n8n Code nodes)

## 📊 Database Schema

### Tables
- `documents` - Master document registry
- `invoices` - Invoice-specific data
- `contracts` - Contract-specific data
- `receipts` - Receipt-specific data
- `validation_queue` - Human review queue

See [database/schema.sql](database/schema.sql) for full schema.

## 🚀 Setup

### Prerequisites
- Node.js 18+
- n8n installed (locally or cloud)
- Supabase account
- Groq API key

### Installation

1. **Clone repository**
```bash
   git clone https://github.com/YOUR_USERNAME/intelligent-document-processing.git
   cd intelligent-document-processing
```

2. **Setup Supabase**
   - Create new Supabase project
   - Run `database/schema.sql`
   - Create Storage bucket: `documents`
   - Get API keys (anon + service_role)

3. **Setup Groq**
   - Get API key from https://console.groq.com/keys

4. **Import n8n Workflows**
   - n8n → Import from File
   - Import `workflows/workflow-1-document-ingestion.json`
   - Import `workflows/workflow-2-ai-classifier.json`

5. **Configure Credentials**
   - Supabase credentials (URL, API keys)
   - Groq API credentials
   - Storage authentication

6. **Activate Workflows**
   - Enable Workflow 1 (Webhook active)
   - Enable Workflow 2 (Schedule active)

See [docs/setup-guide.md](docs/setup-guide.md) for detailed instructions.

## 📖 Usage

### Upload Document via API
```bash
curl -X POST http://localhost:5678/webhook/upload-document \
  -F "data=@invoice.pdf"
```

**Response:**
```json
{
  "success": true,
  "message": "Document uploaded successfully",
  "status": "queued"
}
```

### Query Extracted Data
```sql
-- Find all invoices from ACME Corp
SELECT * FROM invoices WHERE vendor_name = 'ACME Corporation';

-- Total revenue this month
SELECT SUM(total_amount) FROM invoices 
WHERE invoice_date >= DATE_TRUNC('month', CURRENT_DATE);

-- Contracts expiring soon
SELECT * FROM contracts 
WHERE end_date < CURRENT_DATE + INTERVAL '30 days';
```

## 🎯 Key Features

### Confidence-Based Routing
Documents are routed based on AI classification confidence:
- **≥0.8**: Auto-processed (no human review)
- **0.5-0.8**: Flagged for review (normal priority)
- **<0.5**: Manual review required (high priority)

### Type-Specific Extraction
Dedicated extraction pipelines:
- **Invoices**: vendor, amounts, VAT, dates, line items
- **Contracts**: parties, dates, value, terms
- **Receipts**: merchant, payment method, items, category

### Validation Logic
Built-in validation checks:
- VAT calculation verification
- Total amount validation
- Date range checks
- Required field validation

## 📈 Production Considerations

### Scalability
- Processes multiple documents per run
- Configurable batch size
- Schedule frequency adjustable

### Error Handling
- "Always Output Data" enabled on critical nodes
- Validation errors tracked
- Failed extractions logged

### Monitoring
- Processing status tracking
- Confidence scoring
- Queue management
- Audit trail

## 🏆 Industry Recognition

> "This hits a lot of the actually hard parts people skip over, especially the confidence gating and HITL... This is the kind of IDP pipeline that actually survives contact with production."
> 
> — Kudra.ai (IDP Platform)

## 📚 Documentation

- [Architecture Details](docs/architecture.md)
- [Setup Guide](docs/setup-guide.md)
- [API Reference](docs/api-reference.md)

## 🤝 Contributing

Contributions welcome! Please open an issue or PR.

## 📝 License

MIT License - see [LICENSE](LICENSE) file.

## 👤 Author

**Dimitris Kakokefalos**
- GitHub: [https://github.com/DimitrisKakokefalos](https://github.com/YOUR_USERNAME)
- LinkedIn: [linkedin.com/in/dimitris-kakokefalos-0626a729a](https://linkedin.com/in/YOUR_PROFILE)

## 🙏 Acknowledgments

- Built with [n8n](https://n8n.io)
- Powered by [Groq](https://groq.com)
- Storage & DB by [Supabase](https://supabase.com)

---

**⭐ Star this repo if you find it useful!**