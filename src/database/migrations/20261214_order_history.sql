-- Sebelum ada status, semua pesanan yang tersimpan masuk laporan.
ALTER TABLE orders
    ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'completed'
        CHECK (status IN ('pending', 'completed', 'cancelled')),
    ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMP;

ALTER TABLE orders ALTER COLUMN status SET DEFAULT 'pending';

-- Penghapusan akun tidak boleh ikut menghapus nota.
ALTER TABLE orders
    DROP CONSTRAINT fk_users,
    ADD CONSTRAINT fk_users FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE RESTRICT;

-- Harga historis yang berbeda harus direkonsiliasi sebelum detail digabung.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM order_details
        GROUP BY order_id, alat_id
        HAVING MIN(price) <> MAX(price)
    ) THEN
        RAISE EXCEPTION 'Periksa harga berbeda untuk produk yang sama dalam satu pesanan';
    END IF;
END;
$$;

WITH duplicates AS (
    SELECT MIN(id) AS keep_id, SUM(quantity) AS quantity
    FROM order_details
    GROUP BY order_id, alat_id
    HAVING COUNT(*) > 1
)
UPDATE order_details AS d
SET quantity = duplicates.quantity
FROM duplicates
WHERE d.id = duplicates.keep_id;

DELETE FROM order_details AS d
USING order_details AS first_item
WHERE d.order_id = first_item.order_id
  AND d.alat_id = first_item.alat_id
  AND d.id > first_item.id;

CREATE UNIQUE INDEX IF NOT EXISTS uq_order_product
    ON order_details (order_id, alat_id);
