-- ============================================================================
-- FILE   : src/database/migrations/20260827_create_toko_views.sql
-- TUJUAN : View katalog aktif, order, laporan pendapatan, detail order, dan sesi user.
-- PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
-- ============================================================================

CREATE OR REPLACE VIEW vw_all_alat_musik AS
SELECT
    alat_musik.id AS alat_id,
    alat_musik.name,
    alat_musik.category,
    alat_musik.brand,
    alat_musik.price,
    alat_musik.stock_quantity,
    alat_musik.is_active,
    alat_musik.created_at,
    alat_musik.updated_at
FROM alat_musik
ORDER BY alat_musik.id ASC;

CREATE OR REPLACE VIEW vw_active_alat_musik AS
SELECT
    alat_musik.id AS alat_id,
    alat_musik.name,
    alat_musik.category,
    alat_musik.brand,
    alat_musik.price,
    alat_musik.stock_quantity,
    alat_musik.is_active,
    alat_musik.created_at,
    alat_musik.updated_at
FROM alat_musik
WHERE alat_musik.is_active = TRUE
ORDER BY alat_musik.id ASC;

CREATE OR REPLACE VIEW vw_all_orders AS
SELECT
    orders.id AS order_id,
    orders.user_id,
    users.name AS customer_name,
    users.email,
    orders.order_date,
    COALESCE(SUM(order_details.quantity), 0) AS total_items,
    COALESCE(SUM(order_details.price * order_details.quantity), 0) AS total_price
FROM orders
INNER JOIN users
    ON orders.user_id = users.id
LEFT JOIN order_details
    ON orders.id = order_details.order_id
GROUP BY
    orders.id,
    orders.user_id,
    users.name,
    users.email,
    orders.order_date
ORDER BY orders.id ASC;

-- Laporan ringkasan pendapatan per bulan (untuk endpoint reports/dashboard)
CREATE OR REPLACE VIEW vw_monthly_revenue_summary AS
SELECT
   EXTRACT(YEAR FROM orders.order_date)::INT AS year,
   EXTRACT(MONTH FROM orders.order_date)::INT AS month,
   COUNT(DISTINCT orders.id) AS total_orders,
   COUNT(DISTINCT orders.user_id) AS unique_customers,
   COALESCE(SUM(order_details.quantity), 0) AS total_items_sold,
   COALESCE(SUM(order_details.quantity * order_details.price), 0) AS total_revenue,
   COALESCE(
      ROUND(
         SUM(order_details.quantity * order_details.price) 
         / NULLIF(COUNT(DISTINCT orders.id), 0),
         2),
      0) AS avg_order_value
FROM orders
LEFT JOIN order_details
    ON orders.id = order_details.order_id
GROUP BY
    EXTRACT(YEAR FROM orders.order_date),
    EXTRACT(MONTH FROM orders.order_date)
ORDER BY year DESC, month DESC;

CREATE OR REPLACE VIEW vw_order_details AS
SELECT
    order_details.id AS order_detail_id,
    order_details.order_id,
    orders.order_date,
    users.id AS user_id,
    users.name AS customer_name,
    users.email AS customer_email,
    alat_musik.id AS alat_id,
    alat_musik.name,
    alat_musik.category,
    alat_musik.brand,
    order_details.quantity,
    order_details.price,
    (order_details.quantity * order_details.price)::NUMERIC(12, 2) AS subtotal
FROM order_details
INNER JOIN orders ON order_details.order_id = orders.id
INNER JOIN users ON orders.user_id = users.id
INNER JOIN alat_musik ON order_details.alat_id = alat_musik.id
ORDER BY order_details.id ASC;

CREATE OR REPLACE VIEW vw_user_sessions AS
SELECT
    user_sessions.id AS session_id,
    users.id AS user_id,
    users.name,
    users.email,
    users.role,
    user_sessions.is_active,
    CASE
        WHEN user_sessions.is_active = TRUE AND user_sessions.expires_at > NOW() THEN 'Logged In'
        ELSE 'Logged Out'
    END AS status,
    user_sessions.login_at,
    user_sessions.logout_at,
    user_sessions.expires_at
FROM user_sessions
INNER JOIN users ON user_sessions.user_id = users.id
ORDER BY user_sessions.id DESC;

-- Komentar view agar tujuan tiap view terlihat di pgAdmin/SQLTools.
COMMENT ON VIEW vw_all_alat_musik IS 'Semua alat musik, termasuk yang nonaktif (untuk admin/audit).';
COMMENT ON VIEW vw_active_alat_musik IS 'Katalog publik: hanya alat musik dengan is_active TRUE.';
COMMENT ON VIEW vw_all_orders IS 'Ringkasan semua pesanan beserta customer dan total harga.';
COMMENT ON VIEW vw_monthly_revenue_summary IS 'Agregasi pendapatan per bulan untuk laporan admin.';
COMMENT ON VIEW vw_order_details IS 'Detail item pesanan beserta data customer dan alat musik.';
COMMENT ON VIEW vw_user_sessions IS 'Daftar sesi login beserta status aktif/expired.';

-- [TANDA TAMBAH VIEW] Tambahkan view baru di atas baris ini.
