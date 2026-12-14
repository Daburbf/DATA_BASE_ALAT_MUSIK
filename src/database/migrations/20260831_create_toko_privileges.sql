REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO pelanggan_role, admin_role, toko_auth;

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, pelanggan_role, admin_role, toko_auth;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM PUBLIC, pelanggan_role, admin_role, toko_auth;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC, pelanggan_role, admin_role, toko_auth;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
    REVOKE ALL ON TABLES FROM pelanggan_role, admin_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    REVOKE ALL ON SEQUENCES FROM admin_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    REVOKE EXECUTE ON ROUTINES FROM admin_role;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON ROUTINES FROM PUBLIC;

GRANT EXECUTE ON FUNCTION list_active_alat_musik(VARCHAR), get_active_alat_musik_by_id(INT)
    TO pelanggan_role;
GRANT EXECUTE ON FUNCTION list_orders(VARCHAR), get_order_by_id(VARCHAR, INT)
    TO pelanggan_role, admin_role;
GRANT EXECUTE ON PROCEDURE process_order_checkout(VARCHAR, JSONB, INT) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE process_order_cancel(VARCHAR, INT) TO pelanggan_role, admin_role;

GRANT EXECUTE ON FUNCTION
    get_alat_musik_by_id(INT),
    list_monthly_revenue_summary(),
    get_total_revenue_by_month(INT, INT),
    list_user_sessions()
    TO admin_role;
GRANT EXECUTE ON PROCEDURE
    complete_order(VARCHAR, INT),
    create_alat_musik(VARCHAR, VARCHAR, VARCHAR, NUMERIC, INT, INT),
    update_alat_musik(INT, VARCHAR, VARCHAR, VARCHAR, NUMERIC, INT, BOOLEAN),
    delete_alat_musik(INT, VARCHAR)
    TO admin_role;

GRANT EXECUTE ON FUNCTION
    get_user_with_password_by_email(VARCHAR),
    get_active_session_by_token(VARCHAR)
    TO toko_auth;
GRANT EXECUTE ON PROCEDURE
    register_user(VARCHAR, VARCHAR, VARCHAR, INT),
    create_user_session(INT, VARCHAR, TIMESTAMP),
    logout_user_session(VARCHAR)
    TO toko_auth;
