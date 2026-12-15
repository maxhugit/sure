BEGIN;
SET LOCAL lock_timeout='3s';
ALTER TABLE loans ADD COLUMN IF NOT EXISTS payment_interval_months smallint NOT NULL DEFAULT 1 CHECK (payment_interval_months IN (1,3));
COMMIT;
