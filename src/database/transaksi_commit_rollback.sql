-- Jalankan sebagai toko_user di database latihan.
BEGIN;
SELECT id, stock_quantity FROM alat_musik WHERE id = 1 FOR UPDATE;

UPDATE alat_musik
SET stock_quantity = stock_quantity - 1
WHERE id = 1 AND stock_quantity > 0
RETURNING stock_quantity;

ROLLBACK;
SELECT id, stock_quantity FROM alat_musik WHERE id = 1;

-- Transaksi baca saja untuk melihat pesanan yang masuk laporan.
BEGIN READ ONLY;
SELECT order_id, total_price
FROM vw_all_orders
WHERE status = 'completed';
COMMIT;
