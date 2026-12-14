-- Contoh COMMIT, ROLLBACK, dan row locking. File ini tidak dijalankan otomatis.

-- commit (COMMIT dijalankan langsung di dalam stored procedure process_order_checkout)
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

CALL process_order_checkout(2, '[{"alat_id": 1, "quantity": 2}]'::jsonb);

SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

-- rollback (gagal karena stok kurang -> otomatis ROLLBACK)
CALL process_order_checkout(2, '[{"alat_id": 1, "quantity": 99999}]'::jsonb);

SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

-- row locking manual di SQL client
BEGIN;
SELECT * FROM alat_musik WHERE id = 1 FOR UPDATE;
COMMIT;

-- Mau tambah contoh transaksi lain? Taruh di sini.
