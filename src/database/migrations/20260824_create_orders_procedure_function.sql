DROP FUNCTION IF EXISTS get_order_by_id(INT);
DROP FUNCTION IF EXISTS get_orders_by_user_id(INT);
DROP PROCEDURE IF EXISTS process_order_checkout(INT, JSONB, INT);
DROP PROCEDURE IF EXISTS process_order_cancel(INT, INT, VARCHAR);
DROP FUNCTION IF EXISTS validate_user_exists(INT);
DROP FUNCTION IF EXISTS validate_and_get_alat_musik(INT, INT);

CREATE OR REPLACE FUNCTION order_actor(p_token VARCHAR, OUT id INT, OUT role user_role)
LANGUAGE plpgsql STABLE
AS $$
BEGIN
    SELECT u.id, u.role INTO id, role
    FROM users AS u
    JOIN user_sessions AS s ON s.user_id = u.id
    WHERE s.token = p_token
      AND s.is_active
      AND s.expires_at > NOW()
      AND ((u.role = 'customer' AND session_user = 'toko_customer')
        OR (u.role = 'admin' AND session_user = 'toko_admin'));

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid session' USING ERRCODE = '28000';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION list_orders(p_token VARCHAR)
RETURNS SETOF vw_all_orders
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    actor RECORD;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    RETURN QUERY
    SELECT o.*
    FROM vw_all_orders AS o
    WHERE actor.role = 'admin' OR o.user_id = actor.id
    ORDER BY o.order_id;
END;
$$;

CREATE OR REPLACE FUNCTION get_order_by_id(p_token VARCHAR, p_order_id INT)
RETURNS SETOF vw_order_details
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    actor RECORD;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    RETURN QUERY
    SELECT d.*
    FROM vw_order_details AS d
    WHERE d.order_id = p_order_id
      AND (actor.role = 'admin' OR d.user_id = actor.id)
    ORDER BY d.order_detail_id;
END;
$$;

CREATE OR REPLACE PROCEDURE process_order_checkout(
    p_token VARCHAR, p_items JSONB, INOUT p_order_id INT
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    actor RECORD;
    item RECORD;
    unit_price NUMERIC;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    IF actor.role <> 'customer' THEN
        RAISE EXCEPTION 'Customer account required';
    END IF;

    IF jsonb_typeof(p_items) IS DISTINCT FROM 'array' OR p_items = '[]'::JSONB THEN
        RAISE EXCEPTION 'Order items required';
    END IF;

    INSERT INTO orders (user_id) VALUES (actor.id)
    RETURNING id INTO p_order_id;

    -- Kunci produk dalam urutan yang sama meski urutan keranjang berbeda.
    FOR item IN
        SELECT alat_id, SUM(quantity) AS quantity,
               BOOL_AND(COALESCE(quantity > 0, FALSE)) AS valid
        FROM jsonb_to_recordset(p_items) AS i(alat_id INT, quantity INT)
        GROUP BY alat_id
        ORDER BY alat_id
    LOOP
        IF NOT item.valid OR item.quantity > 2147483647 THEN
            RAISE EXCEPTION 'Invalid quantity';
        END IF;

        UPDATE alat_musik
        SET stock_quantity = stock_quantity - item.quantity
        WHERE id = item.alat_id
          AND is_active
          AND stock_quantity >= item.quantity
        RETURNING price INTO unit_price;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Product unavailable or insufficient stock';
        END IF;

        INSERT INTO order_details (order_id, alat_id, quantity, price)
        VALUES (p_order_id, item.alat_id, item.quantity, unit_price);
    END LOOP;
END;
$$;

CREATE OR REPLACE PROCEDURE process_order_cancel(p_token VARCHAR, p_order_id INT)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    actor RECORD;
    current_status TEXT;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    SELECT status INTO current_status
    FROM orders
    WHERE id = p_order_id AND (user_id = actor.id OR actor.role = 'admin')
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order not found';
    END IF;
    IF current_status = 'cancelled' THEN
        RAISE EXCEPTION 'Order already cancelled' USING ERRCODE = 'P0409';
    END IF;

    PERFORM a.id
    FROM alat_musik AS a
    JOIN order_details AS d ON d.alat_id = a.id
    WHERE d.order_id = p_order_id
    ORDER BY a.id
    FOR UPDATE OF a;

    UPDATE alat_musik AS a
    SET stock_quantity = a.stock_quantity + d.quantity
    FROM order_details AS d
    WHERE d.order_id = p_order_id AND d.alat_id = a.id;

    UPDATE orders
    SET status = 'cancelled', cancelled_at = NOW()
    WHERE id = p_order_id;
END;
$$;

CREATE OR REPLACE PROCEDURE complete_order(p_token VARCHAR, p_order_id INT)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    actor RECORD;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    IF actor.role <> 'admin' THEN
        RAISE EXCEPTION 'Admin required';
    END IF;

    UPDATE orders SET status = 'completed'
    WHERE id = p_order_id AND status = 'pending';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order missing or no longer pending' USING ERRCODE = 'P0409';
    END IF;
END;
$$;
