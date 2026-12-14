\set ON_ERROR_STOP on
BEGIN;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pelanggan_role') THEN
        CREATE ROLE pelanggan_role NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'admin_role') THEN
        CREATE ROLE admin_role NOLOGIN;
    END IF;
END;
$$;

CREATE ROLE toko_customer LOGIN IN ROLE pelanggan_role;
CREATE ROLE toko_admin LOGIN IN ROLE admin_role;
CREATE ROLE toko_auth LOGIN;

\password toko_customer
\password toko_admin
\password toko_auth
COMMIT;
