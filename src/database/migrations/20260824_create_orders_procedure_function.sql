-- ============================================================================
-- FILE   : src/database/migrations/20260824_create_orders_procedure_function.sql
-- TUJUAN : Function baca order + procedure checkout/cancel dengan transaksi, validasi stok, dan row locking.
-- PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
-- ============================================================================

-- get_all_orders() dikonversi menjadi VIEW vw_all_orders
-- (lihat: 20260827_create_toko_views.sql)
DROP FUNCTION IF EXISTS get_all_orders();

DROP FUNCTION IF EXISTS get_order_by_id(INT);

CREATE OR REPLACE FUNCTION get_order_by_id(
    p_order_id INT
)
RETURNS TABLE (
   order_id INT,
   user_id INT,
   customer_name VARCHAR,
   email VARCHAR,
   order_date DATE,
   order_detail_id INT,
   alat_id INT,
   name VARCHAR,
   quantity INT,
   price NUMERIC,
   total_price NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
        SELECT
            orders.id AS order_id,
            orders.user_id,
            users.name AS customer_name,
            users.email,
            orders.order_date,
            order_details.id AS order_detail_id,
            alat_musik.id AS alat_id,
            alat_musik.name,
            order_details.quantity,
            order_details.price,
            (order_details.price * order_details.quantity)::NUMERIC AS total_price
        FROM orders
        INNER JOIN users
            ON orders.user_id = users.id
        INNER JOIN order_details
            ON orders.id = order_details.order_id
        INNER JOIN alat_musik
            ON order_details.alat_id = alat_musik.id
        WHERE orders.id = p_order_id
        ORDER BY order_details.id;
END;
$$;

DROP FUNCTION IF EXISTS get_orders_by_user_id(INT);

CREATE OR REPLACE FUNCTION get_orders_by_user_id(
    p_user_id INT
)
RETURNS TABLE (
    order_id INT,
    user_id INT,
    customer_name VARCHAR,
    email VARCHAR,
    order_date DATE,
    total_items BIGINT,
    total_price NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
   RETURN QUERY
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
      WHERE orders.user_id = p_user_id
      GROUP BY
         orders.id,
         orders.user_id,
         users.name,
         users.email,
         orders.order_date
      ORDER BY orders.id ASC;
END;
$$;

CREATE OR REPLACE FUNCTION validate_user_exists(p_user_id INT)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM users WHERE users.id = p_user_id) THEN
        RAISE EXCEPTION 'User with ID % does not exist.', p_user_id;
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION validate_and_get_alat_musik(p_alat_id INT, p_quantity INT)
RETURNS alat_musik
LANGUAGE plpgsql
AS $$
DECLARE
    v_alat alat_musik;
BEGIN
    SELECT *
    INTO v_alat
    FROM alat_musik
    WHERE alat_musik.id = p_alat_id
    FOR UPDATE; -- ROW LOCKING

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alat musik with ID % was not found.', p_alat_id;
    END IF;

    IF v_alat.stock_quantity < p_quantity THEN
        RAISE EXCEPTION 'Insufficient stock for "%". Requested: %, Available: %',
            v_alat.name, p_quantity, v_alat.stock_quantity;
    END IF;

    RETURN v_alat;
END;
$$;

DROP PROCEDURE IF EXISTS process_order_checkout(INT, JSONB);

CREATE OR REPLACE PROCEDURE process_order_checkout(
   p_user_id INT,
   p_items JSONB,
   INOUT p_order_id INT
)
LANGUAGE plpgsql
AS $$
DECLARE
   v_item RECORD;
   v_alat alat_musik;
BEGIN
   IF p_user_id IS NULL OR p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
      ROLLBACK;
      RAISE EXCEPTION 'User ID and non-empty items list are required.';
   END IF;

   PERFORM validate_user_exists(p_user_id);

   INSERT INTO orders (user_id, order_date)
   VALUES (p_user_id, CURRENT_DATE)
   RETURNING orders.id INTO p_order_id;

   FOR v_item IN
      SELECT
         (item->>'alat_id')::INT AS alat_id,
         (item->>'quantity')::INT AS quantity
      FROM jsonb_array_elements(p_items) AS item
   LOOP
      IF v_item.quantity IS NULL OR v_item.quantity <= 0 THEN
         ROLLBACK;
         RAISE EXCEPTION 'Invalid quantity % for alat musik ID %.', v_item.quantity, v_item.alat_id;
      END IF;

      v_alat := validate_and_get_alat_musik(v_item.alat_id, v_item.quantity);

      UPDATE alat_musik
      SET stock_quantity = stock_quantity - v_item.quantity
      WHERE id = v_item.alat_id;

      INSERT INTO order_details (order_id, alat_id, quantity, price)
      VALUES (p_order_id, v_item.alat_id, v_item.quantity, v_alat.price);
   END LOOP;

   COMMIT;
END;
$$;

DROP PROCEDURE IF EXISTS process_order_cancel(INT, INT);

CREATE OR REPLACE PROCEDURE process_order_cancel(
   p_user_id INT,
   p_order_id INT,
   INOUT p_result VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
   IF p_user_id IS NULL OR p_order_id IS NULL THEN
      ROLLBACK;
      RAISE EXCEPTION 'Required parameters must not be NULL';
   END IF;

   PERFORM validate_user_exists(p_user_id);

   IF NOT EXISTS(SELECT 1 FROM orders WHERE orders.id = p_order_id) THEN
      ROLLBACK;
      RAISE EXCEPTION 'Order with ID % does not exist.', p_order_id;
   END IF;

   -- Lock alat_musik rows to prevent race conditions during stock restoration
   PERFORM 1 FROM alat_musik
   INNER JOIN order_details ON alat_musik.id = order_details.alat_id
   WHERE order_details.order_id = p_order_id
   FOR UPDATE OF alat_musik;

   UPDATE alat_musik
   SET stock_quantity = alat_musik.stock_quantity + order_details.quantity
   FROM order_details
   WHERE alat_musik.id = order_details.alat_id AND order_details.order_id = p_order_id;

   DELETE FROM order_details
   WHERE order_details.order_id = p_order_id;

   DELETE FROM orders
   WHERE orders.id = p_order_id;

   COMMIT;

   p_result := 'Order ' || p_order_id || ' canceled successfully';
END;
$$;

-- [TANDA TAMBAH PROCEDURE/TRANSAKSI ORDER] Tambahkan function/procedure/transaksi order baru di atas baris ini.
