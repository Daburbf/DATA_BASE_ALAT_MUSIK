-- ==============================================================================
-- DEMONSTRASI TRANSAKSI BASIS DATA: COMMIT, ROLLBACK & CONCURRENCY CONTROL
-- Mata Kuliah: Manajemen Basis Data (IF2514504)
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. DEMO TRANSAKSI COMMIT (Transaksi Berhasil & Disimpan Permanen)
-- ------------------------------------------------------------------------------
-- Sebelum checkout, cek stok alat_id = 1
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

BEGIN;
-- Pelanggan (user_id = 2) melakukan checkout 2 unit alat musik id = 1
CALL process_order_checkout(2, '[{"alat_id": 1, "quantity": 2}]'::jsonb);

-- Verifikasi perubahan di dalam transaksi: stok berkurang 2
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

-- Commit menyimpan seluruh perubahan secara permanen (Atomis & Durabel)
COMMIT;

-- Cek kembali setelah commit (stok berkurang permanen)
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;


-- ------------------------------------------------------------------------------
-- 2. DEMO TRANSAKSI ROLLBACK (Failure and Recovery / Kegagalan Transaksi)
-- ------------------------------------------------------------------------------
-- Kondisi awal: cek stok alat_id = 1
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

BEGIN;
-- Coba checkout jumlah melebihi stok yang tersedia (misal 9999)
-- Database akan melempar RAISE EXCEPTION 'Insufficient stock...'
-- Seluruh perubahan dibatalkan total (ROLLBACK)
DO $$
BEGIN
    CALL process_order_checkout(2, '[{"alat_id": 1, "quantity": 99999}]'::jsonb);
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Terjadi kegagalan: %. Transaksi akan di-ROLLBACK!', SQLERRM;
        ROLLBACK;
END;
$$;

-- Verifikasi setelah ROLLBACK: stok tetap utuh, tidak ada order palsu dibuat
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;


-- ------------------------------------------------------------------------------
-- 3. DEMO CONCURRENCY CONTROL & ROW LOCKING (FOR UPDATE)
-- ------------------------------------------------------------------------------
-- Memastikan baris dikunci saat proses transaksi berlangsung sehingga
-- terhindar dari kondisi race condition / lost update
BEGIN;
SELECT * FROM alat_musik WHERE id = 1 FOR UPDATE;
-- (Baris id = 1 terkunci eksklusif sampai COMMIT / ROLLBACK)
COMMIT;
