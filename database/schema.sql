-- documents table
CREATE TABLE documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    filename VARCHAR(255) NOT NULL,
    file_path TEXT NOT NULL,
    document_type VARCHAR(50),
    upload_date TIMESTAMP DEFAULT NOW(),
    processed_date TIMESTAMP,
    status VARCHAR(20) DEFAULT 'pending',
    confidence_score DECIMAL(3,2),
    file_hash VARCHAR(64) UNIQUE,
    file_size INTEGER,
    metadata JSONB,
    created_at TIMESTAMP DEFAULT NOW()
);

-- invoices table
CREATE TABLE invoices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID REFERENCES documents(id),
    vendor_name VARCHAR(255),
    vendor_vat VARCHAR(50),
    invoice_number VARCHAR(100),
    invoice_date DATE,
    due_date DATE,
    subtotal NUMERIC(10,2),
    vat_amount NUMERIC(10,2),
    vat_rate NUMERIC(4,2),
    total_amount NUMERIC(10,2),
    currency VARCHAR(10),
    line_items JSONB,
    payment_status VARCHAR(20),
    validated BOOLEAN,
    validation_errors TEXT[],
    created_at TIMESTAMP DEFAULT NOW()
);

-- contracts table
CREATE TABLE contracts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID REFERENCES documents(id),
    party_a VARCHAR(255),
    party_b VARCHAR(255),
    contract_type VARCHAR(100),
    start_date DATE,
    end_date DATE,
    contract_value NUMERIC(12,2),
    key_terms JSONB,
    obligations JSONB,
    renewal_terms TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

-- receipts table
CREATE TABLE receipts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID REFERENCES documents(id),
    merchant_name VARCHAR(255),
    transaction_date TIMESTAMP,
    payment_method VARCHAR(50),
    total_amount NUMERIC(10,2),
    currency VARCHAR(10),
    items JSONB,
    category VARCHAR(100),
    created_at TIMESTAMP DEFAULT NOW()
);

-- validation_queue table
CREATE TABLE validation_queue (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID REFERENCES documents(id),
    reason TEXT,
    priority VARCHAR(20),
    assigned_to UUID,
    resolved BOOLEAN DEFAULT FALSE,
    resolution_notes TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    resolved_at TIMESTAMP
);

-- Indexes
CREATE INDEX idx_documents_status ON documents(status);
CREATE INDEX idx_documents_type ON documents(document_type);
CREATE INDEX idx_invoices_vendor ON invoices(vendor_name);
CREATE INDEX idx_contracts_dates ON contracts(start_date, end_date);
CREATE INDEX idx_receipts_merchant ON receipts(merchant_name);
CREATE INDEX idx_queue_priority ON validation_queue(priority, resolved);
