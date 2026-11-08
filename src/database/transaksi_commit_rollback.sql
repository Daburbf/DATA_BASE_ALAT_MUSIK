-- commit
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

BEGIN;
CALL process_order_checkout(2, '[{"alat_id": 1, "quantity": 2}]'::jsonb);
COMMIT;

SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

-- rollback
BEGIN;
CALL process_order_checkout(2, '[{"alat_id": 1, "quantity": 99999}]'::jsonb);
ROLLBACK;

SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

-- row locking
BEGIN;
SELECT * FROM alat_musik WHERE id = 1 FOR UPDATE;
COMMIT;
