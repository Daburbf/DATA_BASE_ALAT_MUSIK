-- 20261008: Perbaiki pemanggilan fn_checkout_pembelian.
--
-- Penyebab checkout selalu 500 {"success":false,"message":"Terjadi kesalahan pada server"}:
-- di dalam fn_checkout_pembelian, CALL sp_checkout_pembelian memakai argumen pertama
-- p_pembelian_id (tidak ada sebagai parameter/variabel) padahal seharusnya
-- p_pelanggan_id. PostgreSQL melempar 42703 column "p_pembelian_id" does not exist,
-- yang tidak dipetakan di handleError backend sehingga jatuh ke 500 generik.
-- Perbaikan: ganti argumen pertama menjadi p_pelanggan_id. Logika bisnis tidak berubah.

CREATE OR REPLACE FUNCTION fn_checkout_pembelian(
    p_pelanggan_id INT,
    p_items JSONB
)
RETURNS TABLE (
    pembelian_id INT,
    total DECIMAL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_pembelian_id INT;
    v_total DECIMAL;
BEGIN
    CALL sp_checkout_pembelian(
        p_pelanggan_id,
        p_items,
        v_pembelian_id,
        v_total
    );

    pembelian_id := v_pembelian_id;
    total := v_total;
    RETURN NEXT;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

GRANT EXECUTE ON FUNCTION fn_checkout_pembelian(INT, JSONB) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_checkout_pembelian(INT, JSONB) TO admin_role;
