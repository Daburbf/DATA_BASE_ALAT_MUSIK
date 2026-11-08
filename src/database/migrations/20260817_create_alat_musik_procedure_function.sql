-- get_all_alat_musik() dikonversi menjadi VIEW vw_all_alat_musik
-- (lihat: 20260827_create_toko_views.sql)
DROP FUNCTION IF EXISTS get_all_alat_musik();

CREATE OR REPLACE FUNCTION get_alat_musik_by_id(p_id INT)
RETURNS TABLE (
    alat_id INT,
    name VARCHAR,
    category VARCHAR,
    brand VARCHAR,
    price DECIMAL(12, 2),
    stock_quantity INT,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
      SELECT 
         alat_musik.id,
         alat_musik.name,
         alat_musik.category,
         alat_musik.brand,
         alat_musik.price,
         alat_musik.stock_quantity,
         alat_musik.created_at,
         alat_musik.updated_at
      FROM alat_musik
      WHERE alat_musik.id = p_id
      LIMIT 1;
END;
$$;

CREATE OR REPLACE FUNCTION validate_alat_musik_input_required(
    p_price DECIMAL(12, 2),
    p_stock_quantity INT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_price < 0 THEN
        RAISE EXCEPTION 'Price must be a positive value';
    END IF;

    IF p_stock_quantity < 0 THEN
        RAISE EXCEPTION 'Stock quantity must be a positive value';
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION validate_alat_musik_input_optional(
    p_price DECIMAL(12, 2),
    p_stock_quantity INT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_price IS NOT NULL AND p_price < 0 THEN
        RAISE EXCEPTION 'Price must be a positive value';
    END IF;

    IF p_stock_quantity IS NOT NULL AND p_stock_quantity < 0 THEN
        RAISE EXCEPTION 'Stock quantity must be a positive value';
    END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE create_alat_musik(
    p_name VARCHAR,
    p_category VARCHAR,
    p_brand VARCHAR,
    p_price DECIMAL(12, 2),
    p_stock_quantity INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_name IS NULL OR p_category IS NULL OR p_brand IS NULL OR p_price IS NULL OR p_stock_quantity IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Required parameters must not be NULL';
    END IF;

    IF p_price < 0 THEN
        ROLLBACK;
        RAISE EXCEPTION 'Price must be a positive value';
    END IF;

    IF p_stock_quantity < 0 THEN
        ROLLBACK;
        RAISE EXCEPTION 'Stock quantity must be a positive value';
    END IF;

    INSERT INTO alat_musik (name, category, brand, price, stock_quantity)
    VALUES (p_name, p_category, p_brand, p_price, p_stock_quantity);

    COMMIT;
END;
$$;

CREATE OR REPLACE PROCEDURE delete_alat_musik(p_id INT)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_id IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Required parameters must not be NULL';
    END IF;

    DELETE FROM alat_musik
    WHERE alat_musik.id = p_id;

    IF NOT FOUND THEN
        ROLLBACK;
        RAISE EXCEPTION 'Alat musik with ID % not found', p_id;
    END IF;

    COMMIT;
END;
$$;

CREATE OR REPLACE PROCEDURE update_alat_musik(
    p_id INT,
    p_name VARCHAR DEFAULT NULL,
    p_category VARCHAR DEFAULT NULL,
    p_brand VARCHAR DEFAULT NULL,
    p_price DECIMAL(12, 2) DEFAULT NULL,
    p_stock_quantity INT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_price IS NOT NULL AND p_price < 0 THEN
        ROLLBACK;
        RAISE EXCEPTION 'Price must be a positive value';
    END IF;

    IF p_stock_quantity IS NOT NULL AND p_stock_quantity < 0 THEN
        ROLLBACK;
        RAISE EXCEPTION 'Stock quantity must be a positive value';
    END IF;

    UPDATE alat_musik
    SET
        name = COALESCE(p_name, name),
        category = COALESCE(p_category, category),
        brand = COALESCE(p_brand, brand),
        price = COALESCE(p_price, price),
        stock_quantity = COALESCE(p_stock_quantity, stock_quantity)
    WHERE id = p_id;

    IF NOT FOUND THEN
        ROLLBACK;
        RAISE EXCEPTION 'Alat musik with ID % not found', p_id;
    END IF;

    COMMIT;
END;
$$;
