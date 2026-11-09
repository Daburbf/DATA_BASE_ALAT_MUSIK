-- Cabut akses public buat nerapin Least Privilege
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;

-- Ngasih hak akses user schema public ke role aplikasi
GRANT USAGE ON SCHEMA public TO pelanggan_role, admin_role;

-- Hak akses role ke pelanggan (Least Privilege: hanya view dan prosedur tertentu)
GRANT SELECT ON vw_all_alat_musik, vw_all_orders, vw_order_details TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_alat_musik_by_id(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_order_by_id(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION get_orders_by_user_id(INT) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE process_order_checkout(INT, JSONB) TO pelanggan_role;

-- Hak akses role admin (pengelolaan penuh inventaris dan laporan)
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO admin_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO admin_role;
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO admin_role;
