-- ============================================================================
-- FILE   : src/database/migrations/20260817_create_toko_function.sql
-- TUJUAN : Function read-only untuk menghitung total pendapatan per bulan.
-- PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
-- ============================================================================

CREATE OR REPLACE FUNCTION get_total_revenue_by_month(
    p_year INT,
    p_month INT
)
RETURNS DECIMAL 
LANGUAGE plpgsql
AS $$
DECLARE
    total_revenue DECIMAL;
BEGIN
    SELECT 
      SUM(order_details.quantity * order_details.price)
    INTO total_revenue
    FROM orders
    INNER JOIN order_details
      ON orders.id = order_details.order_id
    WHERE EXTRACT(YEAR FROM orders.order_date) = p_year AND EXTRACT(MONTH FROM orders.order_date) = p_month;
    
    RETURN COALESCE(total_revenue, 0);
END;
$$;

-- [TANDA TAMBAH FUNCTION] Tambahkan function baru di atas baris ini, lalu daftarkan grant-nya di 20260831_create_toko_privileges.sql.
