-- Setiap PROCEDURE berjalan dalam transaksi atomik dengan pola self-protect:
--   * Sukses sampai baris terakhir  -> COMMIT  (semua perubahan permanen).
--   * Gagal di baris mana pun       -> EXCEPTION -> ROLLBACK (semua dibatalkan)
--                                      + RAISE (error diteruskan ke backend
--                                        sebagai TM400/TM403/TM404/TM409).
--
-- Dua pola di bawah ini disesuaikan dengan cara procedure dipanggil
-- (aturan PostgreSQL):
--   A. Procedure yang dipanggil lewat CALL langsung dari aplikasi
--      (top-level) BOLEH memuat COMMIT/ROLLBACK eksplisit:
--      sp_tambah_stok, sp_ubah_stok, sp_ubah_status_pembelian,
--      sp_hapus_pelanggan, sp_tambah_stok_batch.
--   B. Procedure yang dipanggil DARI DALAM FUNCTION wrapper
--      (SELECT fn_checkout_pembelian / fn_registrasi_pelanggan -> CALL sp_...)
--      DILARANG memuat COMMIT/ROLLBACK (PostgreSQL error 2D000
--      "invalid transaction termination"). Untuknya, transaksi dipegang oleh
--      query pembungkus: satu SELECT fn_* = satu transaksi, sukses -> COMMIT
--      otomatis, RAISE apa pun -> ROLLBACK otomatis total. Blok EXCEPTION di
--      sini bertugas meneruskan error agar rollback total tetap terjadi.

-- ============================ POLA A: COMMIT/ROLLBACK eksplisit ============================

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

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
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

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

-- Batch penambahan stok: SATU CALL = SATU transaksi (semua item berhasil
-- atau tidak sama sekali). Sengaja TIDAK memanggil sp_tambah_stok di dalam
-- loop, karena COMMIT di procedure dalam tidak boleh bersarang di dalam
-- transaksi batch ini.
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

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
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

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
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

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

-- ============================ POLA B: tanpa COMMIT/ROLLBACK (dipanggil dari FUNCTION) ============================

CREATE OR REPLACE PROCEDURE sp_registrasi_pelanggan(
    p_nama VARCHAR,
    p_email VARCHAR,
    p_password_hash VARCHAR,
    p_telepon VARCHAR,
    p_alamat TEXT,
    INOUT p_pelanggan_id INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_email VARCHAR := lower(trim(p_email));
BEGIN
    IF EXISTS (SELECT 1 FROM admin WHERE email = v_email)
       OR EXISTS (SELECT 1 FROM pelanggan WHERE email = v_email) THEN
        RAISE EXCEPTION 'Email sudah terdaftar' USING ERRCODE = 'TM409';
    END IF;

    INSERT INTO pelanggan (nama, email, password, telepon, alamat)
    VALUES (trim(p_nama), v_email, p_password_hash, p_telepon, p_alamat)
    RETURNING id INTO p_pelanggan_id;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_checkout_pembelian(
    p_pelanggan_id INT,
    p_items JSONB,
    INOUT p_pembelian_id INT DEFAULT NULL,
    INOUT p_total DECIMAL DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    item RECORD;
    v_harga DECIMAL;
    v_stok INT;
    v_total DECIMAL := 0;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pelanggan WHERE id = p_pelanggan_id) THEN
        RAISE EXCEPTION 'Pelanggan dengan ID % tidak ditemukan', p_pelanggan_id USING ERRCODE = 'TM404';
    END IF;

    IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Daftar barang tidak boleh kosong' USING ERRCODE = 'TM400';
    END IF;

    INSERT INTO pembelian (pelanggan_id) VALUES (p_pelanggan_id)
    RETURNING id INTO p_pembelian_id;

    FOR item IN
        SELECT (value->>'alat_id')::INT AS a_id,
               SUM((value->>'jumlah')::INT)::INT AS qty
        FROM jsonb_array_elements(p_items)
        GROUP BY (value->>'alat_id')::INT
        ORDER BY (value->>'alat_id')::INT
    LOOP
        IF item.a_id IS NULL OR item.qty IS NULL OR item.qty <= 0 THEN
            RAISE EXCEPTION 'Setiap barang wajib memiliki alat_id dan jumlah lebih dari 0' USING ERRCODE = 'TM400';
        END IF;

        SELECT a.harga, s.jumlah INTO v_harga, v_stok
        FROM alat_musik a
        JOIN stok s ON s.alat_id = a.id
        WHERE a.id = item.a_id
        FOR UPDATE OF s;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Alat musik dengan ID % tidak ditemukan', item.a_id USING ERRCODE = 'TM404';
        END IF;

        IF v_stok < item.qty THEN
            RAISE EXCEPTION 'Stok alat musik ID % tidak mencukupi (tersisa %)', item.a_id, v_stok USING ERRCODE = 'TM409';
        END IF;

        INSERT INTO detail_pembelian (pembelian_id, alat_id, jumlah, harga_satuan, subtotal)
        VALUES (p_pembelian_id, item.a_id, item.qty, v_harga, fn_hitung_subtotal(v_harga, item.qty));

        UPDATE stok
        SET jumlah = jumlah - item.qty,
            updated_at = CURRENT_TIMESTAMP
        WHERE alat_id = item.a_id;

        v_total := v_total + fn_hitung_subtotal(v_harga, item.qty);
    END LOOP;

    UPDATE pembelian SET total = v_total WHERE id = p_pembelian_id;
    p_total := v_total;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

-- Wrapper FUNCTION pemanggilnya ikut diberi self-protect: error apa pun
-- diteruskan agar satu SELECT fn_* ini me-ROLLBACK total.
CREATE OR REPLACE FUNCTION fn_registrasi_pelanggan(
    p_nama VARCHAR,
    p_email VARCHAR,
    p_password_hash VARCHAR,
    p_telepon VARCHAR,
    p_alamat TEXT
)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_pelanggan_id INT;
BEGIN
    CALL sp_registrasi_pelanggan(
        p_nama,
        p_email,
        p_password_hash,
        p_telepon,
        p_alamat,
        v_pelanggan_id
    );

    RETURN v_pelanggan_id;
EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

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
        p_pembelian_id,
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

-- ============================ PRIVILEGE ============================
-- Procedure baru (dan sp_hapus_pelanggan yang dibuat setelah file privilege)
-- secara default bisa di-EXECUTE oleh PUBLIC, jadi cabut lalu berikan hanya
-- ke role yang berhak. (CREATE OR REPLACE pada procedure lama
-- mempertahankan privilege yang sudah ada.)

REVOKE ALL ON PROCEDURE sp_tambah_stok_batch(JSONB, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) FROM PUBLIC;

GRANT EXECUTE ON PROCEDURE sp_tambah_stok_batch(JSONB, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) TO pelanggan_role, admin_role;
