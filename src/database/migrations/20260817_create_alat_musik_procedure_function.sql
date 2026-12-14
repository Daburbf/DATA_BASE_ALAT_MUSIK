-- ============================================================================
-- FILE   : src/database/migrations/20260817_create_alat_musik_procedure_function.sql
-- TUJUAN : Function baca + procedure CRUD alat musik, termasuk soft delete, hard delete, dan restore.
-- PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
-- ============================================================================

-- get_all_alat_musik() dikonversi menjadi VIEW vw_all_alat_musik
-- (lihat: 20260827_create_toko_views.sql)
DROP FUNCTION IF EXISTS get_all_alat_musik();
DROP FUNCTION IF EXISTS get_alat_musik_by_id(INT);

CREATE OR REPLACE FUNCTION get_alat_musik_by_id(p_id INT)
RETURNS TABLE (
    alat_id INT,
    name VARCHAR,
    category VARCHAR,
    brand VARCHAR,
    price DECIMAL(12, 2),
    stock_quantity INT,
    is_active BOOLEAN,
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
         alat_musik.is_active,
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

DROP PROCEDURE IF EXISTS create_alat_musik(VARCHAR, VARCHAR, VARCHAR, DECIMAL, INT);

CREATE OR REPLACE PROCEDURE create_alat_musik(
    p_name VARCHAR,
    p_category VARCHAR,
    p_brand VARCHAR,
    p_price DECIMAL(12, 2),
    p_stock_quantity INT,
    INOUT p_alat_id INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_name IS NULL OR p_category IS NULL OR p_brand IS NULL OR p_price IS NULL OR p_stock_quantity IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Required parameters must not be NULL';
    END IF;

    PERFORM validate_alat_musik_input_required(p_price, p_stock_quantity);

    INSERT INTO alat_musik (name, category, brand, price, stock_quantity)
    VALUES (p_name, p_category, p_brand, p_price, p_stock_quantity)
    RETURNING alat_musik.id INTO p_alat_id;

    COMMIT;
END;
$$;

DROP PROCEDURE IF EXISTS delete_alat_musik(INT);

CREATE OR REPLACE PROCEDURE delete_alat_musik(
    p_id INT,
    INOUT p_result VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_id IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Required parameters must not be NULL';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM alat_musik WHERE alat_musik.id = p_id) THEN
        ROLLBACK;
        RAISE EXCEPTION 'Alat musik with ID % not found', p_id;
    END IF;

    IF EXISTS (SELECT 1 FROM order_details WHERE order_details.alat_id = p_id) THEN
        -- Soft delete: riwayat pesanan tetap utuh karena baris alat_musik masih ada.
        UPDATE alat_musik
        SET is_active = FALSE
        WHERE alat_musik.id = p_id;

        p_result := 'Alat musik dinonaktifkan (soft delete)';
    ELSE
        -- Hard delete: aman dihapus permanen karena belum pernah dipakai di pesanan.
        DELETE FROM alat_musik
        WHERE alat_musik.id = p_id;

        p_result := 'Alat musik dihapus permanen (hard delete)';
    END IF;

    COMMIT;
END;
$$;

DROP PROCEDURE IF EXISTS update_alat_musik(INT, VARCHAR, VARCHAR, VARCHAR, DECIMAL, INT);

CREATE OR REPLACE PROCEDURE update_alat_musik(
    p_id INT,
    p_name VARCHAR DEFAULT NULL,
    p_category VARCHAR DEFAULT NULL,
    p_brand VARCHAR DEFAULT NULL,
    p_price DECIMAL(12, 2) DEFAULT NULL,
    p_stock_quantity INT DEFAULT NULL,
    p_is_active BOOLEAN DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM validate_alat_musik_input_optional(p_price, p_stock_quantity);

    UPDATE alat_musik
    SET
        name = COALESCE(p_name, name),
        category = COALESCE(p_category, category),
        brand = COALESCE(p_brand, brand),
        price = COALESCE(p_price, price),
        stock_quantity = COALESCE(p_stock_quantity, stock_quantity),
        is_active = COALESCE(p_is_active, is_active)
    WHERE id = p_id;

    IF NOT FOUND THEN
        ROLLBACK;
        RAISE EXCEPTION 'Alat musik with ID % not found', p_id;
    END IF;

    COMMIT;
END;
$$;

-- [TANDA TAMBAH PROCEDURE ALAT MUSIK] Tambahkan function/procedure alat musik baru di atas baris ini.
