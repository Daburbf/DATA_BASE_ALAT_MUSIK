-- 20261007: Hapus COMMIT/ROLLBACK eksplisit dari procedure pola A.
--
-- Penyebab error 2D000 "cannot commit while a subtransaction is active":
-- driver node-postgres (pg) mengirim query BERPARAMETER ($1, $2, ...) lewat
-- extended query protocol yang berjalan di dalam subtransaksi implisit,
-- sehingga COMMIT di dalam procedure selalu gagal. Ini menimpa SEMUA
-- procedure yang di-CALL langsung dari backend dengan parameter:
--   sp_tambah_stok, sp_ubah_stok, sp_tambah_stok_batch,
--   sp_ubah_status_pembelian, sp_hapus_pelanggan.
--
-- Perbaikan: hapus COMMIT/ROLLBACK + blok EXCEPTION-ROLLBACK. Setiap CALL
-- adalah satu statement sehingga PostgreSQL sudah menjalankannya atomik:
-- sukses -> COMMIT otomatis, error apa pun (termasuk RAISE TMxxx) ->
-- ROLLBACK otomatis. Logika bisnis TIDAK berubah.

CREATE OR REPLACE PROCEDURE sp_tambah_stok(
    p_alat_id INT,
    p_jumlah INT,
    p_admin_id INT
)
LANGUAGE plpgsql AS $$
BEGIN
    IF p_jumlah IS NULL OR p_jumlah <= 0 THEN
        RAISE EXCEPTION 'Jumlah penambahan stok harus lebih dari 0' USING ERRCODE = 'TM400';
    END IF;

    UPDATE stok
    SET jumlah = jumlah + p_jumlah,
        admin_id = p_admin_id,
        updated_at = CURRENT_TIMESTAMP
    WHERE alat_id = p_alat_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alat musik dengan ID % tidak ditemukan', p_alat_id USING ERRCODE = 'TM404';
    END IF;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_ubah_stok(
    p_stok_id INT,
    p_jumlah INT,
    p_admin_id INT
)
LANGUAGE plpgsql AS $$
BEGIN
    IF p_jumlah IS NULL OR p_jumlah < 0 THEN
        RAISE EXCEPTION 'Jumlah stok tidak boleh negatif' USING ERRCODE = 'TM400';
    END IF;

    UPDATE stok
    SET jumlah = p_jumlah,
        admin_id = p_admin_id,
        updated_at = CURRENT_TIMESTAMP
    WHERE id = p_stok_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Data stok dengan ID % tidak ditemukan', p_stok_id USING ERRCODE = 'TM404';
    END IF;
END;
$$;

-- Batch penambahan stok: SATU CALL = SATU transaksi atomik (semua item
-- berhasil atau tidak sama sekali). Sengaja TIDAK memanggil sp_tambah_stok
-- di dalam loop agar tidak ada transaksi bersarang.
CREATE OR REPLACE PROCEDURE sp_tambah_stok_batch(
    p_items JSONB,
    p_admin_id INT
)
LANGUAGE plpgsql AS $$
DECLARE
    item RECORD;
    v_count INT;
BEGIN
    IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Daftar item stok tidak boleh kosong' USING ERRCODE = 'TM400';
    END IF;

    SELECT jsonb_array_length(p_items) INTO v_count;
    IF v_count > 100 THEN
        RAISE EXCEPTION 'Maksimal 100 item per batch' USING ERRCODE = 'TM400';
    END IF;

    FOR item IN
        SELECT (value->>'alat_id')::INT AS a_id,
               SUM((value->>'jumlah')::INT)::INT AS qty
        FROM jsonb_array_elements(p_items)
        GROUP BY (value->>'alat_id')::INT
        ORDER BY (value->>'alat_id')::INT
    LOOP
        IF item.a_id IS NULL OR item.qty IS NULL OR item.qty <= 0 THEN
            RAISE EXCEPTION 'Setiap item wajib memiliki alat_id dan jumlah lebih dari 0' USING ERRCODE = 'TM400';
        END IF;

        UPDATE stok
        SET jumlah = jumlah + item.qty,
            admin_id = p_admin_id,
            updated_at = CURRENT_TIMESTAMP
        WHERE alat_id = item.a_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Alat musik dengan ID % tidak ditemukan', item.a_id USING ERRCODE = 'TM404';
        END IF;
    END LOOP;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_ubah_status_pembelian(
    p_pembelian_id INT,
    p_status_baru VARCHAR,
    p_akun_id INT,
    p_role VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_status_lama VARCHAR(20);
    v_pelanggan_id INT;
BEGIN
    IF p_status_baru IS NULL OR p_status_baru NOT IN ('diproses', 'dikirim', 'selesai', 'dibatalkan') THEN
        RAISE EXCEPTION 'Status tujuan tidak valid' USING ERRCODE = 'TM400';
    END IF;

    SELECT status, pelanggan_id INTO v_status_lama, v_pelanggan_id
    FROM pembelian
    WHERE id = p_pembelian_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pembelian dengan ID % tidak ditemukan', p_pembelian_id USING ERRCODE = 'TM404';
    END IF;

    IF p_role = 'pelanggan' THEN
        IF v_pelanggan_id <> p_akun_id THEN
            RAISE EXCEPTION 'Pembelian bukan milik Anda' USING ERRCODE = 'TM403';
        END IF;

        IF p_status_baru NOT IN ('selesai', 'dibatalkan') THEN
            RAISE EXCEPTION 'Pelanggan hanya dapat menyelesaikan atau membatalkan pembelian' USING ERRCODE = 'TM403';
        END IF;
    ELSIF p_role <> 'admin' THEN
        RAISE EXCEPTION 'Role tidak diizinkan mengubah status pembelian' USING ERRCODE = 'TM403';
    END IF;

    IF NOT (
        (v_status_lama = 'pending'  AND p_status_baru IN ('diproses', 'dibatalkan')) OR
        (v_status_lama = 'diproses' AND p_status_baru IN ('dikirim', 'dibatalkan')) OR
        (v_status_lama = 'dikirim'  AND p_status_baru = 'selesai')
    ) THEN
        RAISE EXCEPTION 'Status pembelian tidak dapat diubah dari % ke %', v_status_lama, p_status_baru USING ERRCODE = 'TM409';
    END IF;

    UPDATE pembelian SET status = p_status_baru WHERE id = p_pembelian_id;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_hapus_pelanggan(
    p_pelanggan_id INT,
    p_akun_id INT,
    p_role VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_role = 'pelanggan' THEN
        IF p_pelanggan_id <> p_akun_id THEN
            RAISE EXCEPTION 'Anda hanya dapat menghapus akun milik sendiri' USING ERRCODE = 'TM403';
        END IF;
    ELSIF p_role <> 'admin' THEN
        RAISE EXCEPTION 'Role tidak diizinkan menghapus akun pelanggan' USING ERRCODE = 'TM403';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pelanggan WHERE id = p_pelanggan_id) THEN
        RAISE EXCEPTION 'Pelanggan dengan ID % tidak ditemukan', p_pelanggan_id USING ERRCODE = 'TM404';
    END IF;

    IF EXISTS (SELECT 1 FROM pembelian WHERE pelanggan_id = p_pelanggan_id) THEN
        RAISE EXCEPTION 'Akun pelanggan tidak dapat dihapus karena memiliki riwayat pembelian' USING ERRCODE = 'TM409';
    END IF;

    DELETE FROM pelanggan WHERE id = p_pelanggan_id;
END;
$$;
