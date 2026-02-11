# Setup Guide

Complete guide to set up the Intelligent Document Processing Pipeline from scratch.

## Prerequisites

### Required Software
- **Node.js**: Version 18.x or higher
- **npm** or **yarn**: Package manager
- **Git**: Version control
- **Text editor**: VS Code recommended

### Required Accounts
- **Supabase**: Database and storage (https://supabase.com)
- **Groq**: AI API access (https://console.groq.com)
- **GitHub**: Version control (optional)

---

## Part 1: Environment Setup

### 1.1 Install n8n

**Option A: Local Installation (Recommended for Development)**
```bash
# Install n8n globally
npm install -g n8n

# Start n8n
n8n start

# Access at: http://localhost:5678
```

**Option B: Docker**
```bash
# Pull and run n8n container
docker run -it --rm \
  --name n8n \
  -p 5678:5678 \
  -v ~/.n8n:/home/node/.n8n \
  n8nio/n8n
```

**Option C: n8n Cloud**

- Sign up at https://n8n.io
- No local installation needed

---

### 1.2 Clone Repository
```bash
# Clone the project
git clone https://github.com/YOUR_USERNAME/intelligent-document-processing.git
cd intelligent-document-processing
```

---

## Part 2: Supabase Setup

### 2.1 Create Supabase Project

1. Go to https://supabase.com
2. Click **"New Project"**
3. Fill in details:
   - **Name**: `idp-production` (or your choice)
   - **Database Password**: Generate strong password
   - **Region**: Choose closest to you
4. Wait for project creation (~2 minutes)

---

### 2.2 Run Database Schema

1. **Supabase Dashboard → SQL Editor**
2. **New Query**
3. Copy contents from `database/schema.sql`
4. Click **Run**
5. Verify tables created: **Table Editor** should show:
   - documents
   - invoices
   - contracts
   - receipts
   - validation_queue

---

### 2.3 Create Storage Bucket

1. **Supabase Dashboard → Storage**
2. **New Bucket**
3. **Name**: `documents`
4. **Public bucket**: **OFF** (keep private)
5. **Create bucket**

---

### 2.4 Get API Credentials

1. **Supabase Dashboard → Project Settings → API**
2. Copy these values:
```
Project URL: https://YOUR_PROJECT_ID.supabase.co
anon (public) key: eyJhbGc...
service_role (secret) key: eyJhbGc...
```

⚠️ **IMPORTANT**: Never commit service_role key to version control!

---

## Part 3: Groq API Setup

### 3.1 Get Groq API Key

1. Go to https://console.groq.com
2. **Sign up / Log in**
3. **API Keys** → **Create API Key**
4. **Name**: `idp-pipeline`
5. **Copy** the key (shown only once!)
```
API Key: gsk_...
```

---

## Part 4: n8n Configuration

### 4.1 Import Workflows

1. **n8n Dashboard** → **Workflows**
2. **Import from File** (top right)
3. **Select**: `workflows/workflow-1-document-ingestion.json`
4. Click **Import**
5. Repeat for `workflows/workflow-2-ai-classifier.json`

---

### 4.2 Configure Credentials

#### Supabase Credential

1. **n8n → Credentials** → **Add Credential**
2. Search for **Supabase**
3. **Credential name**: `Intelligent Document Processing Pipeline`
4. Fill in:
```
   Host: https://YOUR_PROJECT_ID.supabase.co
   Service Role Secret: eyJhbGc... (from step 2.4)
```
5. **Save**

#### Groq API Credential

1. **Credentials** → **Add Credential**
2. Search for **Groq**
3. **Credential name**: `Groq AI`
4. Fill in:
```
   API Key: gsk_... (from step 3.1)
```
5. **Save**

#### Supabase Storage Auth (Header Auth)

1. **Credentials** → **Add Credential**
2. **Generic Credential Type** → **Header Auth**
3. **Credential name**: `Supabase Storage Auth`
4. Fill in:
```
   Header Name: Authorization
   Header Value: Bearer YOUR_SERVICE_ROLE_KEY
```
5. **Save**

---

### 4.3 Update Workflow 1 (Document Ingestion)

1. Open **"Intelligent Document Processing Pipeline"**
2. Click **"HTTP Request"** node (Fetch File from Storage)
3. Verify URL:
```
   https://YOUR_PROJECT_ID.supabase.co/storage/v1/object/{{ $json.file_path }}
```
4. **Update** `YOUR_PROJECT_ID` with your actual Supabase project ID
5. **Save**

---

### 4.4 Update Workflow 2 (AI Classifier)

1. Open **"AI Document Classifier"**
2. Check all **Supabase** nodes have correct credential selected
3. Check **HTTP Request** node (Fetch File) has correct URL
4. **Save**

---

### 4.5 Activate Workflows

1. **Workflow 1** → Toggle **Active** (top right)
2. **Workflow 2** → Toggle **Active**

---

## Part 5: Testing

### 5.1 Test Document Upload
```bash
# Create test file
echo "INVOICE
Invoice Number: INV-2026-001
From: ACME Corporation
Date: 2026-02-07
Total: €1,984
VAT (24%): €384" > test-invoice.txt

# Upload via API
curl -X POST http://localhost:5678/webhook/upload-document \
  -F "data=@test-invoice.txt"
```

**Expected Response:**
```json
{
  "success": true,
  "message": "Document uploaded successfully",
  "status": "queued"
}
```

---

### 5.2 Verify Upload in Supabase

1. **Supabase → Table Editor → documents**
2. Should see new row:
```
   status: pending
   filename: test-invoice.txt
   file_hash: ...
```

3. **Storage → documents bucket**
4. Should see uploaded file

---

### 5.3 Wait for AI Processing

- Workflow 2 runs every 5 minutes
- Wait up to 5 minutes for processing
- Or manually execute: **Workflow 2** → **Execute Workflow**

---

### 5.4 Verify Processing Results

1. **Supabase → documents table**
```
   status: processed (if high confidence)
   document_type: invoice
   confidence_score: 0.XX
   processed_date: [timestamp]
```

2. **Supabase → invoices table**
   - Should see extracted invoice data
   - vendor_name, total_amount, etc.

3. **Supabase → validation_queue table**
   - If low confidence, should see queue record
   - priority: high/normal

---

## Part 6: Troubleshooting

### Common Issues

#### Issue 1: "Workflow not triggering"
**Solution**:
- Check workflow is **Active**
- For Workflow 2: Check schedule time in **Schedule Trigger** node
- For Workflow 1: Verify webhook URL is accessible

#### Issue 2: "Supabase connection error"
**Solution**:
- Verify credentials in n8n
- Check Supabase project is not paused (free tier auto-pauses)
- Verify service_role key is correct

#### Issue 3: "File upload fails"
**Solution**:
- Check Storage bucket exists and is named `documents`
- Verify storage authentication (Header Auth credential)
- Check file size (default limit: 50MB)

#### Issue 4: "AI classification returns empty"
**Solution**:
- Verify Groq API key is valid
- Check API quota (free tier limits)
- Verify file content is extractable (not binary-only PDF)

#### Issue 5: "Duplicate detection not working"
**Solution**:
- Check `file_hash` column has UNIQUE constraint
- Verify hash generation in **Extract File Metadata** node
- Test with exact same file twice

---

## Part 7: Production Deployment

### 7.1 Environment Variables

Create `.env` file (DO NOT commit):
```bash
# Supabase
SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co
SUPABASE_SERVICE_ROLE_KEY=eyJhbGc...

# Groq
GROQ_API_KEY=gsk_...

# n8n
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=your-secure-password
```

---

### 7.2 Deploy n8n

**Option A: VPS (DigitalOcean, Linode, Hetzner)**
```bash
# SSH to server
ssh root@your-server-ip

# Install Node.js
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt-get install -y nodejs

# Install n8n
npm install -g n8n

# Run with PM2 (process manager)
npm install -g pm2
pm2 start n8n
pm2 save
pm2 startup
```

**Option B: Docker**
```bash
# Create docker-compose.yml
version: '3.8'
services:
  n8n:
    image: n8nio/n8n
    ports:
      - "5678:5678"
    environment:
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=${N8N_PASSWORD}
    volumes:
      - n8n_data:/home/node/.n8n

volumes:
  n8n_data:

# Start
docker-compose up -d
```

**Option C: n8n Cloud**
- Already deployed!
- Just activate workflows

---

### 7.3 Secure the Webhook

**Add API Key Authentication**:

1. Edit **Workflow 1**
2. After **Webhook** node, add **IF** node:
```
   Condition: {{ $('Webhook').item.json.headers['x-api-key'] }} equals YOUR_SECRET_KEY
   True: Continue
   False: Respond with 401 Unauthorized
```

---

### 7.4 Monitoring

**Set up health checks**:
- Monitor n8n uptime (UptimeRobot, Pingdom)
- Check database connections
- Alert on failed workflows (n8n has built-in error workflows)

---

## Part 8: Advanced Configuration

### 8.1 Increase Processing Frequency

**Workflow 2 → Schedule Trigger**:
- Change from 5 minutes to 1 minute (higher throughput)
- Or use Webhook trigger for real-time (advanced)

---

### 8.2 Handle PDF Files

**Install PDF parser**:

Add **Code** node before "Extract File Content":
```javascript
// For PDF files
const pdfParse = require('pdf-parse');

const buffer = Buffer.from(binaryData.data, 'base64');
const pdfData = await pdfParse(buffer);
const textContent = pdfData.text;
```

Note: Requires pdf-parse package in n8n environment

---

### 8.3 Add Email Notifications

After **"Queue - High Priority"**:

1. Add **Gmail** or **Send Email** node
2. Configure:
```
   To: admin@yourcompany.com
   Subject: High Priority Document Review Required
   Body: Document {{ $json.document_id }} needs manual review
```

---

## Part 9: Maintenance

### Regular Tasks

**Daily**:
- Check validation_queue for unresolved items
- Monitor Groq API usage

**Weekly**:
- Review processing metrics
- Check for failed workflow executions
- Update AI prompts based on errors

**Monthly**:
- Backup database (Supabase does automatic backups)
- Review and archive processed documents
- Check storage usage

---

## Support & Resources

### Documentation
- n8n: https://docs.n8n.io
- Supabase: https://supabase.com/docs
- Groq: https://console.groq.com/docs

### Community
- n8n Forum: https://community.n8n.io
- Discord: https://discord.gg/n8n

### Issues
- GitHub Issues: https://github.com/YOUR_USERNAME/intelligent-document-processing/issues

---

## Next Steps

1. ✅ Complete setup
2. ✅ Test with sample documents
3. ✅ Review extracted data quality
4. 📈 Customize for your use case
5. 🚀 Deploy to production

---

**Congratulations! Your IDP Pipeline is ready!** 🎉
```

---

## 3. LICENSE
```
MIT License

Copyright (c) 2026 Dimitris [Your Last Name]

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.