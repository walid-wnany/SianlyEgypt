CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE branches (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), code VARCHAR(30) UNIQUE NOT NULL,
 name VARCHAR(150) NOT NULL, address TEXT, is_active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE warehouses (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), branch_id UUID NOT NULL REFERENCES branches(id),
 code VARCHAR(30) UNIQUE NOT NULL, name VARCHAR(150) NOT NULL, is_active BOOLEAN DEFAULT TRUE
);
CREATE TABLE app_users (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), full_name VARCHAR(160) NOT NULL,
 email VARCHAR(254) UNIQUE NOT NULL, password_hash TEXT NOT NULL,
 role VARCHAR(40) NOT NULL CHECK (role IN ('owner','manager','accountant','warehouse','sales','technician','support')),
 branch_id UUID REFERENCES branches(id), is_active BOOLEAN DEFAULT TRUE,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE customers (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), customer_code BIGSERIAL UNIQUE,
 barcode VARCHAR(80) UNIQUE NOT NULL, full_name VARCHAR(180) NOT NULL,
 phone VARCHAR(30) NOT NULL, whatsapp_phone VARCHAR(30), address TEXT, notes TEXT,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE suppliers (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), supplier_code BIGSERIAL UNIQUE,
 name VARCHAR(180) NOT NULL, phone VARCHAR(30), address TEXT,
 opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0, created_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE products (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), sku VARCHAR(60) UNIQUE NOT NULL,
 name VARCHAR(180) NOT NULL, category VARCHAR(80) NOT NULL, unit VARCHAR(30) DEFAULT 'قطعة',
 sale_price NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (sale_price >= 0),
 purchase_cost NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (purchase_cost >= 0),
 min_stock NUMERIC(14,3) NOT NULL DEFAULT 0, is_active BOOLEAN DEFAULT TRUE
);
CREATE TABLE customer_devices (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), customer_id UUID NOT NULL REFERENCES customers(id),
 product_id UUID REFERENCES products(id), serial_number VARCHAR(100), installed_at DATE,
 warranty_until DATE, location TEXT, notes TEXT
);
CREATE TABLE filter_change_plans (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), device_id UUID NOT NULL REFERENCES customer_devices(id),
 stage_name VARCHAR(100) NOT NULL, interval_days INTEGER NOT NULL CHECK (interval_days > 0),
 last_changed_at DATE, next_due_at DATE, is_active BOOLEAN DEFAULT TRUE
);
CREATE TABLE service_visits (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), customer_id UUID NOT NULL REFERENCES customers(id),
 device_id UUID REFERENCES customer_devices(id), assigned_to UUID REFERENCES app_users(id),
 visit_type VARCHAR(40) NOT NULL, scheduled_at TIMESTAMPTZ, completed_at TIMESTAMPTZ,
 status VARCHAR(30) NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','in_progress','completed','cancelled')),
 labor_cost NUMERIC(14,2) NOT NULL DEFAULT 0, notes TEXT, created_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE stock_movements (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), warehouse_id UUID NOT NULL REFERENCES warehouses(id),
 product_id UUID NOT NULL REFERENCES products(id),
 movement_type VARCHAR(20) NOT NULL CHECK (movement_type IN ('opening','purchase','sale','return_in','return_out','adjustment','transfer')),
 quantity NUMERIC(14,3) NOT NULL CHECK (quantity > 0), unit_cost NUMERIC(14,2) DEFAULT 0,
 reference_type VARCHAR(40), reference_id UUID, created_by UUID REFERENCES app_users(id),
 created_at TIMESTAMPTZ DEFAULT now()
);
CREATE TABLE purchase_invoices (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), invoice_no VARCHAR(60) UNIQUE NOT NULL,
 supplier_id UUID NOT NULL REFERENCES suppliers(id), invoice_date DATE DEFAULT CURRENT_DATE,
 subtotal NUMERIC(14,2) DEFAULT 0, discount NUMERIC(14,2) DEFAULT 0,
 total NUMERIC(14,2) DEFAULT 0, paid NUMERIC(14,2) DEFAULT 0, status VARCHAR(30) DEFAULT 'posted'
);
CREATE TABLE sales_invoices (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), invoice_no VARCHAR(60) UNIQUE NOT NULL,
 customer_id UUID REFERENCES customers(id), invoice_date DATE DEFAULT CURRENT_DATE,
 subtotal NUMERIC(14,2) DEFAULT 0, discount NUMERIC(14,2) DEFAULT 0,
 total NUMERIC(14,2) DEFAULT 0, paid NUMERIC(14,2) DEFAULT 0, status VARCHAR(30) DEFAULT 'posted'
);
CREATE TABLE cashboxes (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), code VARCHAR(30) UNIQUE NOT NULL,
 name VARCHAR(120) NOT NULL, opening_balance NUMERIC(14,2) DEFAULT 0, is_active BOOLEAN DEFAULT TRUE
);
CREATE TABLE cash_transactions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), cashbox_id UUID NOT NULL REFERENCES cashboxes(id),
 transaction_type VARCHAR(20) NOT NULL CHECK (transaction_type IN ('receipt','payment','expense','transfer')),
 amount NUMERIC(14,2) NOT NULL CHECK (amount > 0), transaction_date TIMESTAMPTZ DEFAULT now(),
 description TEXT NOT NULL, reference_type VARCHAR(40), reference_id UUID, created_by UUID REFERENCES app_users(id)
);
CREATE TABLE expenses (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), expense_date DATE DEFAULT CURRENT_DATE,
 category VARCHAR(100) NOT NULL, amount NUMERIC(14,2) NOT NULL CHECK (amount > 0),
 description TEXT NOT NULL, cashbox_id UUID REFERENCES cashboxes(id), created_by UUID REFERENCES app_users(id)
);
CREATE TABLE audit_log (
 id BIGSERIAL PRIMARY KEY, user_id UUID REFERENCES app_users(id), action VARCHAR(100) NOT NULL,
 entity_type VARCHAR(80) NOT NULL, entity_id UUID, details JSONB DEFAULT '{}'::jsonb,
 created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_customers_phone ON customers(phone);
CREATE INDEX idx_devices_customer ON customer_devices(customer_id);
CREATE INDEX idx_filter_due ON filter_change_plans(next_due_at) WHERE is_active = TRUE;
CREATE INDEX idx_visits_schedule ON service_visits(scheduled_at);
CREATE INDEX idx_stock_product ON stock_movements(product_id, warehouse_id);
CREATE INDEX idx_audit_created ON audit_log(created_at);

INSERT INTO branches(code,name) VALUES ('MAIN','الفرع الرئيسي') ON CONFLICT DO NOTHING;
INSERT INTO warehouses(branch_id,code,name)
 SELECT id,'MAIN-WH','المخزن الرئيسي' FROM branches WHERE code='MAIN' ON CONFLICT DO NOTHING;
INSERT INTO cashboxes(code,name) VALUES ('MAIN-CASH','الخزينة الرئيسية') ON CONFLICT DO NOTHING;
