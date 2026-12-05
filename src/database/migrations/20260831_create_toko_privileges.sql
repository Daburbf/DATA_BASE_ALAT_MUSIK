DO $$
BEGIN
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
GRANT USAGE ON SCHEMA public TO toko_user, pelanggan_role, admin_role;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;

GRANT SELECT ON vw_all_alat_musik, vw_all_orders, vw_order_details, vw_top_selling_alat_musik TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_alat_musik_by_id(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_order_by_id(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_orders_by_user_id(INT) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE process_order_checkout(INT, JSONB) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE process_order_cancel(INT, INT) TO pelanggan_role;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO admin_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO admin_role;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO admin_role;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO toko_user;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO toko_user;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO toko_user;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT ON TABLES TO pelanggan_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT ALL PRIVILEGES ON TABLES TO admin_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT ALL PRIVILEGES ON SEQUENCES TO admin_role;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT EXECUTE ON ROUTINES TO admin_role;
