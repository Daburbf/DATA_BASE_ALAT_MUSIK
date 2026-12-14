-- ============================================================================
-- FILE   : src/database/migrations/20260831_create_toko_privileges.sql
-- TUJUAN : Role database, grant/revoke, dan default privileges untuk object SQL.
-- PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
-- ============================================================================

DO $$
BEGIN
    -- Password lokal proyek: TokoMusik123 (sama dengan .env). Ganti di production.
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'toko_user') THEN
        CREATE USER toko_user WITH PASSWORD 'TokoMusik123';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pelanggan_role') THEN
        CREATE ROLE pelanggan_role;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'admin_role') THEN
        CREATE ROLE admin_role;
    END IF;
END
$$;

GRANT CONNECT ON DATABASE toko_alat_musik TO toko_user;
GRANT ALL PRIVILEGES ON DATABASE toko_alat_musik TO toko_user;
GRANT USAGE ON SCHEMA public TO toko_user, pelanggan_role, admin_role;
GRANT ALL PRIVILEGES ON SCHEMA public TO toko_user;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;

GRANT SELECT ON vw_all_alat_musik, vw_active_alat_musik, vw_all_orders, vw_order_details TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_alat_musik_by_id(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_order_by_id(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_orders_by_user_id(INT) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE process_order_checkout(INT, JSONB, INT) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE process_order_cancel(INT, INT, VARCHAR) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE create_user_session(INT, VARCHAR, TIMESTAMP) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE logout_user_session(VARCHAR) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_active_session_by_token(VARCHAR) TO pelanggan_role;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO admin_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO admin_role;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO admin_role;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO toko_user;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO toko_user;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO toko_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT ALL PRIVILEGES ON TABLES TO toko_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT ALL PRIVILEGES ON SEQUENCES TO toko_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT EXECUTE ON ROUTINES TO toko_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT ON TABLES TO pelanggan_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT ALL PRIVILEGES ON TABLES TO admin_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT ALL PRIVILEGES ON SEQUENCES TO admin_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT EXECUTE ON ROUTINES TO admin_role;

-- [TANDA TAMBAH GRANT] Tambahkan grant/revoke untuk object baru di atas baris ini.
