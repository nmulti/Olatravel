-- Travel AI Enterprise System — علا للسفر والسياحة
-- PostgreSQL 15+ migration
-- Run once with a privileged database role.

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS citext;

CREATE TYPE user_role AS ENUM ('developer', 'general_manager', 'staff');
CREATE TYPE account_status AS ENUM ('active', 'suspended', 'invited');
CREATE TYPE api_provider AS ENUM ('whatsapp_twilio', 'amadeus', 'sabre', 'travelport', 'openai', 'anthropic', 'gemini', 'other');
CREATE TYPE conversation_status AS ENUM ('active', 'escalated_to_staff', 'closed');
CREATE TYPE booking_status AS ENUM ('inquiry', 'quoted', 'pending_payment', 'confirmed', 'ticketed', 'modified', 'refunded', 'cancelled');
CREATE TYPE audit_action AS ENUM ('create', 'read', 'update', 'delete', 'login', 'logout', 'rotate', 'test', 'escalate');

CREATE TABLE users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name varchar(255) NOT NULL,
  email citext UNIQUE NOT NULL,
  password_hash text NOT NULL,
  role user_role NOT NULL DEFAULT 'staff',
  status account_status NOT NULL DEFAULT 'invited',
  preferred_locale varchar(10) NOT NULL DEFAULT 'ar',
  timezone varchar(64) NOT NULL DEFAULT 'Africa/Khartoum',
  last_login_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- The first developer is seeded by the deployment script; never store a plaintext password.
INSERT INTO users (full_name, email, password_hash, role, status)
VALUES ('Mustafa Mohamed', 'mustafa.mohamed38@gmail.com', 'REPLACE_WITH_ARGON2ID_HASH', 'developer', 'active')
ON CONFLICT (email) DO NOTHING;

CREATE TABLE api_keys (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider api_provider NOT NULL,
  label varchar(120) NOT NULL,
  encrypted_key bytea NOT NULL, -- application-layer AES-256-GCM ciphertext
  key_fingerprint char(64) NOT NULL, -- HMAC/SHA-256 fingerprint for duplicate detection; not reversible
  is_active boolean NOT NULL DEFAULT true,
  last_tested_at timestamptz,
  last_test_ok boolean,
  created_by uuid NOT NULL REFERENCES users(id),
  updated_by uuid REFERENCES users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, label),
  UNIQUE (key_fingerprint)
);

CREATE TABLE whatsapp_conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_phone varchar(50) NOT NULL,
  customer_name varchar(255),
  language varchar(10) NOT NULL DEFAULT 'ar',
  lead_score smallint NOT NULL DEFAULT 0 CHECK (lead_score BETWEEN 0 AND 100),
  status conversation_status NOT NULL DEFAULT 'active',
  assigned_to uuid REFERENCES users(id),
  last_interaction timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_conversations_status_last ON whatsapp_conversations(status, last_interaction DESC);
CREATE INDEX idx_conversations_phone ON whatsapp_conversations(customer_phone);

CREATE TABLE conversation_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES whatsapp_conversations(id) ON DELETE CASCADE,
  direction varchar(10) NOT NULL CHECK (direction IN ('inbound', 'outbound')),
  sender_type varchar(20) NOT NULL CHECK (sender_type IN ('customer', 'ai_agent', 'staff', 'system')),
  body text NOT NULL,
  provider_message_id varchar(255),
  metadata jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_messages_conversation_created ON conversation_messages(conversation_id, created_at);

CREATE TABLE bookings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid REFERENCES whatsapp_conversations(id),
  customer_phone varchar(50) NOT NULL,
  customer_name varchar(255),
  booking_type varchar(30) NOT NULL CHECK (booking_type IN ('flight', 'hotel', 'package', 'visa', 'other')),
  provider varchar(100),
  external_reference varchar(255),
  status booking_status NOT NULL DEFAULT 'inquiry',
  currency char(3) NOT NULL DEFAULT 'SDG',
  quoted_amount numeric(14,2) CHECK (quoted_amount >= 0),
  final_amount numeric(14,2) CHECK (final_amount >= 0),
  assigned_to uuid REFERENCES users(id),
  travel_data jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_bookings_status_updated ON bookings(status, updated_at DESC);

CREATE TABLE audit_logs (
  id bigserial PRIMARY KEY,
  actor_id uuid REFERENCES users(id),
  action audit_action NOT NULL,
  entity_type varchar(80) NOT NULL,
  entity_id uuid,
  ip_address inet,
  metadata jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_audit_actor_created ON audit_logs(actor_id, created_at DESC);

CREATE TABLE agent_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  agent_name varchar(80) NOT NULL CHECK (agent_name IN ('whatsapp', 'smart_travel', 'marketing', 'bi_executive')),
  status varchar(20) NOT NULL CHECK (status IN ('queued', 'running', 'completed', 'failed')),
  input jsonb NOT NULL DEFAULT '{}',
  output jsonb,
  error_message text,
  started_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END $$;
CREATE TRIGGER users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER api_keys_updated_at BEFORE UPDATE ON api_keys FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER bookings_updated_at BEFORE UPDATE ON bookings FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Recommended RLS policy pattern: enable RLS and apply policies in the API service after
-- setting app.current_user_id per transaction. Do not rely on frontend role checks.
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE api_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

-- Mandatory footer text for every UI route:
-- جميع الحقوق محفوظة لشركة علا للسفر والسياحة © 2026
