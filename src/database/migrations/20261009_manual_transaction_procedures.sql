-- 20261009: Semua transaksi tulis MANUAL di dalam PROCEDURE (COMMIT/ROLLBACK eksplisit).
--
-- Permintaan: tiap transaksi harus ada COMMIT saat sukses dan ROLLBACK saat gagal,
-- ditulis manual di procedure, JANGAN mengandalkan COMMIT/ROLLBACK otomatis PostgreSQL.
--
-- Aturan PostgreSQL yang wajib dipatuhi agar COMMIT manual bisa jalan:
--   1. Procedure yang memuat COMMIT/ROLLBACK HANYA boleh dipanggil lewat CALL
--      top-level (tidak dari dalam FUNCTION, DO, atau procedure lain).
--      Karena itu wrapper fn_registrasi_pelanggan / fn_checkout_pembelian DIHAPUS —
--      backend wajib CALL sp_* langsung. (Kalau procedure ber-COMMIT dipanggil dari
--      dalam FUNCTION -> error 2D000 "invalid transaction termination".)
--   2. Backend wajib memanggil CALL dengan SIMPLE query protocol (teks SQL sudah
--      berisi literal, TANPA parameter $1/$2/...). Driver node-postgres (pg)
--      mengirim query berparameter lewat extended protocol yang berjalan di dalam
--      subtransaksi implisit sehingga COMMIT di dalam procedure selalu gagal
--      dengan error 2D000 "cannot commit while a subtransaction is active".
--      Lihat src/utils/sql-literal.ts + repository (CALL sp_... tanpa $n).
--
-- Isi file ini:
--   A. Procedure tulis ulang dengan pola manual:
--        BEGIN ... COMMIT; EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE; END;
--      - sp_registrasi_pelanggan, sp_checkout_pembelian
--      - sp_tambah_stok, sp_ubah_stok, sp_tambah_stok_batch
--      - sp_ubah_status_pembelian, sp_hapus_pelanggan
--   B. Procedure BARU untuk kategori & alat musik (sebelumnya hanya function
--      fn_tambah_* yang mengandalkan commit otomatis):
--      - sp_tambah_kategori, sp_ubah_kategori, sp_hapus_kategori
--      - sp_tambah_alat, sp_ubah_alat, sp_hapus_alat
--   C. DROP wrapper fn_registrasi_pelanggan & fn_checkout_pembelian.
--   D. Privilege: cabut dari PUBLIC, berikan ke admin_role / pelanggan_role.

-- ============================ DROP WRAPPER (penyebab 2D000) ============================

DROP FUNCTION IF EXISTS fn_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT);
DROP FUNCTION IF EXISTS fn_checkout_pembelian(INT, JSONB);

-- ============================ A1. AUTH: registrasi pelanggan ============================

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

    -- MANUAL: sukses -> kunci permanen.
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        -- MANUAL: gagal di baris mana pun -> batalkan semuanya.
        ROLLBACK;
        RAISE;
END;
$$;

-- ============================ A2. PEMBELIAN: checkout ============================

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

    -- MANUAL: satu checkout = satu transaksi, sukses semua -> COMMIT.
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        -- MANUAL: satu item gagal (stok kurang / alat hilang) -> ROLLBACK total.
        ROLLBACK;
        RAISE;
END;
$$;

-- ============================ A3. STOK ============================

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

-- Batch: SATU CALL = SATU transaksi manual. Sengaja TIDAK memanggil sp_tambah_stok
-- di dalam loop agar tidak ada COMMIT bersarang.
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

-- ============================ A4. STATUS PEMBELIAN ============================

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

-- ============================ A5. HAPUS PELANGGAN ============================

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

-- ============================ B1. KATEGORI (procedure manual, pengganti fn_*) ============================

CREATE OR REPLACE PROCEDURE sp_tambah_kategori(
    p_nama VARCHAR,
    p_deskripsi TEXT,
    INOUT p_id INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_nama IS NULL OR trim(p_nama) = '' THEN
        RAISE EXCEPTION 'Nama kategori wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    INSERT INTO kategori (nama_kategori, deskripsi)
    VALUES (trim(p_nama), NULLIF(p_deskripsi, ''))
    RETURNING id INTO p_id;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_ubah_kategori(
    p_id INT,
    p_nama VARCHAR,
    p_deskripsi TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_nama IS NULL OR trim(p_nama) = '' THEN
        RAISE EXCEPTION 'Nama kategori wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    UPDATE kategori
    SET nama_kategori = trim(p_nama),
        deskripsi = NULLIF(p_deskripsi, '')
    WHERE id = p_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kategori dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_hapus_kategori(
    p_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    DELETE FROM kategori WHERE id = p_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kategori dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

-- ============================ B2. ALAT MUSIK (procedure manual, pengganti fn_*) ============================

CREATE OR REPLACE PROCEDURE sp_tambah_alat(
    p_kategori_id INT,
    p_nama_alat VARCHAR,
    p_deskripsi TEXT,
    p_harga DECIMAL,
    INOUT p_id INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_nama_alat IS NULL OR trim(p_nama_alat) = '' THEN
        RAISE EXCEPTION 'Nama alat wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    IF p_harga IS NULL OR p_harga <= 0 THEN
        RAISE EXCEPTION 'Harga wajib lebih dari 0' USING ERRCODE = 'TM400';
    END IF;

    IF p_kategori_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM kategori WHERE id = p_kategori_id) THEN
        RAISE EXCEPTION 'Kategori dengan ID % tidak ditemukan', p_kategori_id USING ERRCODE = 'TM404';
    END IF;

    INSERT INTO alat_musik (kategori_id, nama_alat, deskripsi, harga)
    VALUES (p_kategori_id, trim(p_nama_alat), NULLIF(p_deskripsi, ''), p_harga)
    RETURNING id INTO p_id;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_ubah_alat(
    p_id INT,
    p_kategori_id INT,
    p_nama_alat VARCHAR,
    p_deskripsi TEXT,
    p_harga DECIMAL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_nama_alat IS NULL OR trim(p_nama_alat) = '' THEN
        RAISE EXCEPTION 'Nama alat wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    IF p_harga IS NULL OR p_harga <= 0 THEN
        RAISE EXCEPTION 'Harga wajib lebih dari 0' USING ERRCODE = 'TM400';
    END IF;

    IF p_kategori_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM kategori WHERE id = p_kategori_id) THEN
        RAISE EXCEPTION 'Kategori dengan ID % tidak ditemukan', p_kategori_id USING ERRCODE = 'TM404';
    END IF;

    UPDATE alat_musik
    SET kategori_id = p_kategori_id,
        nama_alat = trim(p_nama_alat),
        deskripsi = NULLIF(p_deskripsi, ''),
        harga = p_harga
    WHERE id = p_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alat musik dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_hapus_alat(
    p_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    DELETE FROM alat_musik WHERE id = p_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alat musik dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
$$;

-- ============================ D. PRIVILEGE ============================
-- Procedure/function baru otomatis bisa di-EXECUTE oleh PUBLIC, jadi cabut dulu
-- lalu berikan hanya ke role yang berhak. (CREATE OR REPLACE pada procedure lama
-- mempertahankan privilege yang sudah ada, jadi REVOKE+GRANT diulang agar pasti.)

REVOKE ALL ON PROCEDURE sp_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_checkout_pembelian(INT, JSONB, INT, DECIMAL) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_stok(INT, INT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_stok(INT, INT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_stok_batch(JSONB, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_status_pembelian(INT, VARCHAR, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_kategori(VARCHAR, TEXT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_kategori(INT, VARCHAR, TEXT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_kategori(INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_alat(INT, VARCHAR, TEXT, DECIMAL, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_alat(INT, INT, VARCHAR, TEXT, DECIMAL) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_alat(INT) FROM PUBLIC;

GRANT EXECUTE ON PROCEDURE sp_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT, INT) TO pelanggan_role, admin_role;
GRANT EXECUTE ON PROCEDURE sp_checkout_pembelian(INT, JSONB, INT, DECIMAL) TO pelanggan_role, admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_status_pembelian(INT, VARCHAR, INT, VARCHAR) TO pelanggan_role, admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) TO pelanggan_role, admin_role;

GRANT EXECUTE ON PROCEDURE sp_tambah_stok(INT, INT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_stok(INT, INT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_stok_batch(JSONB, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_kategori(VARCHAR, TEXT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_kategori(INT, VARCHAR, TEXT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_kategori(INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_alat(INT, VARCHAR, TEXT, DECIMAL, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_alat(INT, INT, VARCHAR, TEXT, DECIMAL) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_alat(INT) TO admin_role;
