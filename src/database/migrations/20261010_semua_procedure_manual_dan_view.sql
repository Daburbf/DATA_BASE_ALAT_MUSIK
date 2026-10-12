-- 20261010: SEMUA procedure pakai TRANSAKSI MANUAL (COMMIT/ROLLBACK eksplisit) + SEMUA view.
--
-- Tujuan file ini (satu file lengkap, tidak ada yang terlewat):
--   1. Setiap procedure yang MENULIS data (INSERT/UPDATE/DELETE) WAJIB punya pola manual:
--        BEGIN ... COMMIT; EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE; END;
--      Sukses  -> COMMIT eksplisit (kunci permanen, BUKAN commit otomatis bawaan PostgreSQL).
--      Gagal   -> ROLLBACK eksplisit (semua dibatalkan total) + RAISE (error TMxxx ke backend).
--   2. Mencakup SEMUA tabel: admin, pelanggan, kategori, alat_musik, stok,
--      pembelian, detail_pembelian, log_aktivitas. Tidak ada operasi tulis yang tertinggal.
--   3. Mencakup SEMUA view (15 view): 5 view dasar + 10 view controller/laporan.
--
-- Aturan PostgreSQL agar COMMIT manual bisa jalan (WAJIB dipatuhi backend):
--   1. Procedure ber-COMMIT hanya boleh dipanggil lewat CALL top-level,
--      TIDAK dari dalam FUNCTION / DO / procedure lain (kalau dilanggar -> error 2D000).
--      Karena itu wrapper fn_registrasi_pelanggan / fn_checkout_pembelian DI-DROP di sini.
--   2. Backend WAJIB panggil CALL dengan SIMPLE query protocol (teks SQL berisi literal,
--      TANPA $1/$2/...). Query berparameter ($n) jalan di subtransaksi implisit sehingga
--      COMMIT selalu gagal 2D000. Lihat src/utils/sql-literal.ts (sqlInt/sqlString/dll).
--
-- Daftar procedure di file ini (21 procedure, semua manual COMMIT/ROLLBACK):
--   AUTH/PELANGGAN : sp_registrasi_pelanggan, sp_ubah_pelanggan, sp_hapus_pelanggan
--   ADMIN          : sp_tambah_admin, sp_ubah_admin, sp_hapus_admin
--   KATEGORI       : sp_tambah_kategori, sp_ubah_kategori, sp_hapus_kategori
--   ALAT MUSIK     : sp_tambah_alat, sp_ubah_alat, sp_hapus_alat
--   STOK           : sp_tambah_stok, sp_kurangi_stok, sp_ubah_stok, sp_tambah_stok_batch
--   PEMBELIAN      : sp_checkout_pembelian, sp_ubah_status_pembelian, sp_hapus_pembelian
--   LOG            : sp_tambah_log_aktivitas, sp_hapus_log_lama
--
-- Daftar view di file ini (15 view):
--   Dasar (5)  : v_katalog_alat, v_stok_alat, v_riwayat_pembelian, v_alat_terlaris,
--                v_log_aktivitas_terbaru
--   Controller/Laporan (10): v_daftar_admin, v_daftar_pelanggan, v_daftar_kategori,
--                v_daftar_alat, v_ringkasan_stok, v_daftar_pembelian, v_detail_pembelian,
--                v_pendapatan_per_kategori, v_penjualan_per_bulan, v_log_aktivitas

-- ============================ BAGIAN 0: DROP WRAPPER PENYEBAB 2D000 ============================
-- Wrapper FUNCTION yang memanggil CALL sp_* dari dalam FUNCTION dilarang digabung dengan
-- COMMIT manual (error 2D000 "invalid transaction termination"). Backend wajib CALL sp_*
-- langsung, jadi wrapper ini dihapus permanen di sini (idempotent, aman diulang).

DROP FUNCTION IF EXISTS fn_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT);
DROP FUNCTION IF EXISTS fn_checkout_pembelian(INT, JSONB);

-- ============================ BAGIAN 1: HELPER READ-ONLY (tanpa transaksi tulis) ============================
-- Function murni baca/hitung: TIDAK butuh COMMIT/ROLLBACK (tidak menulis data).

CREATE OR REPLACE FUNCTION fn_hitung_subtotal(p_harga DECIMAL, p_jumlah INT)
RETURNS DECIMAL LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
    RETURN p_harga * p_jumlah;
END;
$$;

CREATE OR REPLACE FUNCTION fn_ambil_akun_login(p_email VARCHAR)
RETURNS TABLE (
    akun_id INT,
    nama VARCHAR,
    email VARCHAR,
    password VARCHAR,
    role VARCHAR
)
LANGUAGE sql STABLE AS $$
    SELECT a.id, a.nama, a.email, a.password, 'admin'::VARCHAR
    FROM admin a
    WHERE a.email = lower(trim(p_email))
    UNION ALL
    SELECT p.id, p.nama, p.email, p.password, 'pelanggan'::VARCHAR
    FROM pelanggan p
    WHERE p.email = lower(trim(p_email))
    LIMIT 1;
$$;

-- ============================ BAGIAN 2: SEMUA VIEW (15 VIEW) ============================
-- View = query baca tersimpan, tidak butuh transaksi. Dibuat ulang lengkap di sini agar
-- satu file ini menjadi sumber kebenaran tunggal untuk seluruh view aplikasi.

-- ---- 2A. View dasar (5) ----

CREATE OR REPLACE VIEW v_katalog_alat AS
SELECT
    a.id AS alat_id,
    a.nama_alat,
    a.deskripsi,
    a.harga,
    k.id AS kategori_id,
    k.nama_kategori,
    COALESCE(s.jumlah, 0) AS jumlah_stok
FROM alat_musik a
LEFT JOIN kategori k ON a.kategori_id = k.id
LEFT JOIN stok s ON s.alat_id = a.id
ORDER BY a.id DESC;

CREATE OR REPLACE VIEW v_stok_alat AS
SELECT
    s.id AS stok_id,
    s.alat_id,
    a.nama_alat,
    s.jumlah,
    ad.nama AS nama_admin,
    s.updated_at
FROM stok s
JOIN alat_musik a ON s.alat_id = a.id
LEFT JOIN admin ad ON s.admin_id = ad.id
ORDER BY s.id DESC;

CREATE OR REPLACE VIEW v_riwayat_pembelian AS
SELECT
    p.id AS pembelian_id,
    p.pelanggan_id,
    pl.nama AS nama_pelanggan,
    p.status,
    p.total,
    p.created_at AS tanggal_pembelian,
    COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'alat_id', d.alat_id,
                'nama_alat', a.nama_alat,
                'jumlah', d.jumlah,
                'harga_satuan', d.harga_satuan,
                'subtotal', d.subtotal
            ) ORDER BY d.id
        ) FILTER (WHERE d.id IS NOT NULL),
        '[]'::jsonb
    ) AS rincian
FROM pembelian p
JOIN pelanggan pl ON p.pelanggan_id = pl.id
LEFT JOIN detail_pembelian d ON d.pembelian_id = p.id
LEFT JOIN alat_musik a ON d.alat_id = a.id
GROUP BY
    p.id,
    p.pelanggan_id,
    pl.nama,
    p.status,
    p.total,
    p.created_at
ORDER BY p.id DESC;

CREATE OR REPLACE VIEW v_alat_terlaris AS
SELECT
    a.id AS alat_id,
    a.nama_alat,
    SUM(d.jumlah)::INT AS total_terjual,
    SUM(d.subtotal) AS total_pendapatan
FROM detail_pembelian d
JOIN pembelian p ON d.pembelian_id = p.id
JOIN alat_musik a ON d.alat_id = a.id
WHERE p.status = 'selesai'
GROUP BY a.id, a.nama_alat
ORDER BY total_terjual DESC, a.id ASC;

CREATE OR REPLACE VIEW v_log_aktivitas_terbaru AS
SELECT
    id AS log_id,
    sumber_event,
    keterangan,
    created_at
FROM log_aktivitas
ORDER BY id DESC
LIMIT 100;

-- ---- 2B. View controller / laporan (10) ----

CREATE OR REPLACE VIEW v_daftar_admin AS
SELECT
    id AS admin_id,
    nama,
    email,
    created_at
FROM admin
ORDER BY id DESC;

CREATE OR REPLACE VIEW v_daftar_pelanggan AS
SELECT
    pl.id AS pelanggan_id,
    pl.nama,
    pl.email,
    pl.telepon,
    pl.alamat,
    pl.created_at,
    COUNT(p.id)::INT AS jumlah_pembelian,
    COALESCE(SUM(CASE WHEN p.status = 'selesai' THEN p.total ELSE 0 END), 0) AS total_belanja
FROM pelanggan pl
LEFT JOIN pembelian p ON p.pelanggan_id = pl.id
GROUP BY
    pl.id,
    pl.nama,
    pl.email,
    pl.telepon,
    pl.alamat,
    pl.created_at
ORDER BY pl.id DESC;

CREATE OR REPLACE VIEW v_daftar_kategori AS
SELECT
    k.id,
    k.nama_kategori,
    k.deskripsi,
    k.created_at,
    COUNT(a.id)::INT AS jumlah_alat,
    COALESCE(SUM(s.jumlah), 0)::INT AS total_stok
FROM kategori k
LEFT JOIN alat_musik a ON a.kategori_id = k.id
LEFT JOIN stok s ON s.alat_id = a.id
GROUP BY
    k.id,
    k.nama_kategori,
    k.deskripsi,
    k.created_at
ORDER BY k.id DESC;

CREATE OR REPLACE VIEW v_daftar_alat AS
SELECT
    a.id AS alat_id,
    a.nama_alat,
    a.deskripsi,
    a.harga,
    k.id AS kategori_id,
    k.nama_kategori,
    COALESCE(s.jumlah, 0) AS jumlah_stok,
    s.id AS stok_id,
    a.created_at
FROM alat_musik a
LEFT JOIN kategori k ON a.kategori_id = k.id
LEFT JOIN stok s ON s.alat_id = a.id
ORDER BY a.id DESC;

CREATE OR REPLACE VIEW v_ringkasan_stok AS
SELECT
    COUNT(*)::INT AS total_alat,
    COALESCE(SUM(jumlah), 0)::INT AS total_unit,
    (COUNT(*) FILTER (WHERE jumlah = 0))::INT AS stok_kosong,
    (COUNT(*) FILTER (WHERE jumlah > 0 AND jumlah <= 5))::INT AS stok_menipis
FROM stok;

CREATE OR REPLACE VIEW v_daftar_pembelian AS
SELECT
    p.id AS pembelian_id,
    p.pelanggan_id,
    pl.nama AS nama_pelanggan,
    pl.email AS email_pelanggan,
    p.status,
    p.total,
    COUNT(d.id)::INT AS jumlah_item,
    p.created_at AS tanggal_pembelian
FROM pembelian p
JOIN pelanggan pl ON p.pelanggan_id = pl.id
LEFT JOIN detail_pembelian d ON d.pembelian_id = p.id
GROUP BY
    p.id,
    p.pelanggan_id,
    pl.nama,
    pl.email,
    p.status,
    p.total,
    p.created_at
ORDER BY p.id DESC;

CREATE OR REPLACE VIEW v_detail_pembelian AS
SELECT
    d.id AS detail_id,
    d.pembelian_id,
    p.pelanggan_id,
    pl.nama AS nama_pelanggan,
    d.alat_id,
    a.nama_alat,
    k.nama_kategori,
    d.jumlah,
    d.harga_satuan,
    d.subtotal,
    p.status AS status_pembelian,
    p.created_at AS tanggal_pembelian
FROM detail_pembelian d
JOIN pembelian p ON d.pembelian_id = p.id
JOIN pelanggan pl ON p.pelanggan_id = pl.id
JOIN alat_musik a ON d.alat_id = a.id
LEFT JOIN kategori k ON a.kategori_id = k.id
ORDER BY d.id DESC;

CREATE OR REPLACE VIEW v_pendapatan_per_kategori AS
SELECT
    k.id AS kategori_id,
    k.nama_kategori,
    COUNT(DISTINCT p.id)::INT AS jumlah_transaksi,
    COALESCE(SUM(d.jumlah) FILTER (WHERE p.id IS NOT NULL), 0)::INT AS total_terjual,
    COALESCE(SUM(d.subtotal) FILTER (WHERE p.id IS NOT NULL), 0) AS total_pendapatan
FROM kategori k
LEFT JOIN alat_musik a ON a.kategori_id = k.id
LEFT JOIN detail_pembelian d ON d.alat_id = a.id
LEFT JOIN pembelian p ON d.pembelian_id = p.id AND p.status = 'selesai'
GROUP BY
    k.id,
    k.nama_kategori
ORDER BY total_pendapatan DESC;

CREATE OR REPLACE VIEW v_penjualan_per_bulan AS
SELECT
    EXTRACT(YEAR FROM p.created_at)::INT AS tahun,
    EXTRACT(MONTH FROM p.created_at)::INT AS bulan,
    COUNT(DISTINCT p.id)::INT AS jumlah_transaksi,
    COALESCE(SUM(d.jumlah), 0)::INT AS jumlah_item,
    COALESCE(SUM(d.subtotal), 0) AS pendapatan
FROM pembelian p
JOIN detail_pembelian d ON d.pembelian_id = p.id
WHERE p.status = 'selesai'
GROUP BY 1, 2
ORDER BY 1 DESC, 2 DESC;

CREATE OR REPLACE VIEW v_log_aktivitas AS
SELECT
    id AS log_id,
    sumber_event,
    keterangan,
    created_at
FROM log_aktivitas
ORDER BY id DESC;

-- ============================ BAGIAN 3: SEMUA PROCEDURE (21) — TRANSAKSI MANUAL ============================
-- Pola WAJIB setiap procedure di bawah:
--   BEGIN
--     <validasi + INSERT/UPDATE/DELETE>
--     COMMIT;                       -- MANUAL: sukses -> kunci permanen
--   EXCEPTION WHEN OTHERS THEN
--     ROLLBACK;                     -- MANUAL: gagal di baris mana pun -> batalkan total
--     RAISE;                        -- teruskan error TM400/TM403/TM404/TM409 ke backend
--   END;
-- JANGAN andalkan COMMIT/ROLLBACK otomatis PostgreSQL: keduanya ditulis eksplisit.

-- ---- 3A. PELANGGAN: registrasi ----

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
    IF p_nama IS NULL OR trim(p_nama) = '' THEN
        RAISE EXCEPTION 'Nama pelanggan wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF v_email IS NULL OR v_email = '' THEN
        RAISE EXCEPTION 'Email pelanggan wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF p_password_hash IS NULL OR p_password_hash = '' THEN
        RAISE EXCEPTION 'Password pelanggan wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    IF EXISTS (SELECT 1 FROM admin WHERE email = v_email)
       OR EXISTS (SELECT 1 FROM pelanggan WHERE email = v_email) THEN
        RAISE EXCEPTION 'Email sudah terdaftar' USING ERRCODE = 'TM409';
    END IF;

    INSERT INTO pelanggan (nama, email, password, telepon, alamat)
    VALUES (trim(p_nama), v_email, p_password_hash, NULLIF(trim(COALESCE(p_telepon, '')), ''), NULLIF(p_alamat, ''))
    RETURNING id INTO p_pelanggan_id;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3B. PELANGGAN: ubah profil (lengkap: nama, email, telepon, alamat + cek hak akses) ----

CREATE OR REPLACE PROCEDURE sp_ubah_pelanggan(
    p_id INT,
    p_nama VARCHAR,
    p_email VARCHAR,
    p_telepon VARCHAR,
    p_alamat TEXT,
    p_akun_id INT,
    p_role VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_email VARCHAR := lower(trim(p_email));
BEGIN
    IF p_role = 'pelanggan' THEN
        IF p_id <> p_akun_id THEN
            RAISE EXCEPTION 'Anda hanya dapat mengubah profil milik sendiri' USING ERRCODE = 'TM403';
        END IF;
    ELSIF p_role <> 'admin' THEN
        RAISE EXCEPTION 'Role tidak diizinkan mengubah profil pelanggan' USING ERRCODE = 'TM403';
    END IF;

    IF p_nama IS NULL OR trim(p_nama) = '' THEN
        RAISE EXCEPTION 'Nama pelanggan wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF v_email IS NULL OR v_email = '' THEN
        RAISE EXCEPTION 'Email pelanggan wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    IF EXISTS (SELECT 1 FROM admin WHERE email = v_email)
       OR EXISTS (SELECT 1 FROM pelanggan WHERE email = v_email AND id <> p_id) THEN
        RAISE EXCEPTION 'Email sudah dipakai akun lain' USING ERRCODE = 'TM409';
    END IF;

    UPDATE pelanggan
    SET nama = trim(p_nama),
        email = v_email,
        telepon = NULLIF(trim(COALESCE(p_telepon, '')), ''),
        alamat = NULLIF(p_alamat, '')
    WHERE id = p_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pelanggan dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3C. PELANGGAN: hapus akun ----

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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3D. ADMIN: tambah / ubah / hapus (melengkapi CRUD tabel admin) ----

CREATE OR REPLACE PROCEDURE sp_tambah_admin(
    p_nama VARCHAR,
    p_email VARCHAR,
    p_password_hash VARCHAR,
    INOUT p_id INT DEFAULT NULL
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_email VARCHAR := lower(trim(p_email));
BEGIN
    IF p_nama IS NULL OR trim(p_nama) = '' THEN
        RAISE EXCEPTION 'Nama admin wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF v_email IS NULL OR v_email = '' THEN
        RAISE EXCEPTION 'Email admin wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF p_password_hash IS NULL OR p_password_hash = '' THEN
        RAISE EXCEPTION 'Password admin wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    IF EXISTS (SELECT 1 FROM admin WHERE email = v_email)
       OR EXISTS (SELECT 1 FROM pelanggan WHERE email = v_email) THEN
        RAISE EXCEPTION 'Email sudah terdaftar' USING ERRCODE = 'TM409';
    END IF;

    INSERT INTO admin (nama, email, password)
    VALUES (trim(p_nama), v_email, p_password_hash)
    RETURNING id INTO p_id;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_ubah_admin(
    p_id INT,
    p_nama VARCHAR,
    p_email VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_email VARCHAR := lower(trim(p_email));
BEGIN
    IF p_nama IS NULL OR trim(p_nama) = '' THEN
        RAISE EXCEPTION 'Nama admin wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF v_email IS NULL OR v_email = '' THEN
        RAISE EXCEPTION 'Email admin wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    IF EXISTS (SELECT 1 FROM admin WHERE email = v_email AND id <> p_id)
       OR EXISTS (SELECT 1 FROM pelanggan WHERE email = v_email) THEN
        RAISE EXCEPTION 'Email sudah dipakai akun lain' USING ERRCODE = 'TM409';
    END IF;

    UPDATE admin
    SET nama = trim(p_nama),
        email = v_email
    WHERE id = p_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Admin dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_hapus_admin(
    p_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM admin WHERE id = p_id) THEN
        RAISE EXCEPTION 'Admin dengan ID % tidak ditemukan', p_id USING ERRCODE = 'TM404';
    END IF;

    IF (SELECT COUNT(*) FROM admin) <= 1 THEN
        RAISE EXCEPTION 'Admin terakhir tidak dapat dihapus' USING ERRCODE = 'TM409';
    END IF;

    DELETE FROM admin WHERE id = p_id;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3E. KATEGORI: tambah / ubah / hapus ----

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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3F. ALAT MUSIK: tambah / ubah / hapus ----
-- Catatan: trigger trg_buat_stok_awal otomatis membuat baris stok(jumlah=0) tiap alat baru;
-- INSERT alat + INSERT stok trigger menjadi SATU transaksi manual yang di-COMMIT bersama.
-- Trigger trg_cegah_hapus_alat_terjual menolak hapus alat yang punya riwayat pembelian.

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

    COMMIT; -- MANUAL sukses (termasuk baris stok awal dari trigger)
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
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

    COMMIT; -- MANUAL sukses (baris stok ikut terhapus via ON DELETE CASCADE)
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal (termasuk penolakan trigger bila ada riwayat jual)
        RAISE;
END;
$$;

-- ---- 3G. STOK: tambah / kurangi / ubah / batch ----

CREATE OR REPLACE PROCEDURE sp_tambah_stok(
    p_alat_id INT,
    p_jumlah INT,
    p_admin_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_kurangi_stok(
    p_alat_id INT,
    p_jumlah INT,
    p_admin_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_stok INT;
BEGIN
    IF p_jumlah IS NULL OR p_jumlah <= 0 THEN
        RAISE EXCEPTION 'Jumlah pengurangan stok harus lebih dari 0' USING ERRCODE = 'TM400';
    END IF;

    SELECT jumlah INTO v_stok FROM stok WHERE alat_id = p_alat_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alat musik dengan ID % tidak ditemukan', p_alat_id USING ERRCODE = 'TM404';
    END IF;

    IF v_stok < p_jumlah THEN
        RAISE EXCEPTION 'Stok tidak mencukupi (tersisa %, diminta %)', v_stok, p_jumlah USING ERRCODE = 'TM409';
    END IF;

    UPDATE stok
    SET jumlah = jumlah - p_jumlah,
        admin_id = p_admin_id,
        updated_at = CURRENT_TIMESTAMP
    WHERE alat_id = p_alat_id;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_ubah_stok(
    p_stok_id INT,
    p_jumlah INT,
    p_admin_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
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

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- Batch: SATU CALL = SATU transaksi manual. Sengaja TIDAK memanggil sp_tambah_stok di dalam
-- loop agar tidak ada COMMIT bersarang (PostgreSQL melarang transaksi bersarang).

CREATE OR REPLACE PROCEDURE sp_tambah_stok_batch(
    p_items JSONB,
    p_admin_id INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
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

    COMMIT; -- MANUAL sukses: semua item masuk, atau tidak sama sekali
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal: satu item bermasalah -> seluruh batch dibatalkan
        RAISE;
END;
$$;

-- ---- 3H. PEMBELIAN: checkout (transaksi terbesar: header + N detail + N pengurangan stok) ----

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

    COMMIT; -- MANUAL sukses: satu checkout = satu transaksi (header+detail+stok dikunci bersama)
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal: satu item gagal (stok kurang/alat hilang) -> ROLLBACK total
        RAISE;
END;
$$;

-- ---- 3I. PEMBELIAN: ubah status (alur pending->diproses->dikirim->selesai, atau batal) ----
-- Catatan: trigger trg_kembalikan_stok otomatis mengembalikan stok saat status -> 'dibatalkan',
-- ikut dalam transaksi manual yang sama (di-COMMIT bersama di bawah).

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

    COMMIT; -- MANUAL sukses (termasuk pengembalian stok trigger bila dibatalkan)
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3J. PEMBELIAN: hapus pembelian (hanya pending/dibatalkan; stok dikembalikan manual) ----

CREATE OR REPLACE PROCEDURE sp_hapus_pembelian(
    p_pembelian_id INT,
    p_akun_id INT,
    p_role VARCHAR
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_status VARCHAR(20);
    v_pelanggan_id INT;
BEGIN
    SELECT status, pelanggan_id INTO v_status, v_pelanggan_id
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
    ELSIF p_role <> 'admin' THEN
        RAISE EXCEPTION 'Role tidak diizinkan menghapus pembelian' USING ERRCODE = 'TM403';
    END IF;

    IF v_status NOT IN ('pending', 'dibatalkan') THEN
        RAISE EXCEPTION 'Hanya pembelian pending atau dibatalkan yang dapat dihapus (status saat ini: %)', v_status USING ERRCODE = 'TM409';
    END IF;

    -- Kembalikan stok hanya bila status masih pending (status dibatalkan sudah
    -- dikembalikan otomatis oleh trigger trg_kembalikan_stok saat pembatalan).
    IF v_status = 'pending' THEN
        UPDATE stok s
        SET jumlah = s.jumlah + d.jumlah,
            updated_at = CURRENT_TIMESTAMP
        FROM detail_pembelian d
        WHERE d.pembelian_id = p_pembelian_id
          AND s.alat_id = d.alat_id;
    END IF;

    DELETE FROM detail_pembelian WHERE pembelian_id = p_pembelian_id;
    DELETE FROM pembelian WHERE id = p_pembelian_id;

    COMMIT; -- MANUAL sukses: stok kembali + detail + header terhapus bersama
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ---- 3K. LOG: tambah log + bersih log lama ----

CREATE OR REPLACE PROCEDURE sp_tambah_log_aktivitas(
    p_sumber VARCHAR,
    p_keterangan TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_sumber IS NULL OR trim(p_sumber) = '' THEN
        RAISE EXCEPTION 'Sumber event wajib diisi' USING ERRCODE = 'TM400';
    END IF;
    IF p_keterangan IS NULL OR trim(p_keterangan) = '' THEN
        RAISE EXCEPTION 'Keterangan log wajib diisi' USING ERRCODE = 'TM400';
    END IF;

    INSERT INTO log_aktivitas (sumber_event, keterangan)
    VALUES (trim(p_sumber), trim(p_keterangan));

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_hapus_log_lama(
    p_hari INT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF p_hari IS NULL OR p_hari < 1 THEN
        RAISE EXCEPTION 'Jumlah hari minimal 1' USING ERRCODE = 'TM400';
    END IF;

    DELETE FROM log_aktivitas
    WHERE created_at < CURRENT_TIMESTAMP - (p_hari || ' days')::INTERVAL;

    COMMIT; -- MANUAL sukses
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; -- MANUAL gagal
        RAISE;
END;
$$;

-- ============================ BAGIAN 4: PRIVILEGE ============================
-- Procedure baru otomatis bisa di-EXECUTE oleh PUBLIC, jadi cabut dulu lalu berikan
-- hanya ke role yang berhak. (CREATE OR REPLACE pada procedure lama mempertahankan
-- privilege lama, jadi REVOKE+GRANT diulang agar pasti benar.)

REVOKE ALL ON PROCEDURE sp_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_pelanggan(INT, VARCHAR, VARCHAR, VARCHAR, TEXT, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_admin(VARCHAR, VARCHAR, VARCHAR, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_admin(INT, VARCHAR, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_admin(INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_kategori(VARCHAR, TEXT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_kategori(INT, VARCHAR, TEXT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_kategori(INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_alat(INT, VARCHAR, TEXT, DECIMAL, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_alat(INT, INT, VARCHAR, TEXT, DECIMAL) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_alat(INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_stok(INT, INT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_kurangi_stok(INT, INT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_stok(INT, INT, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_stok_batch(JSONB, INT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_checkout_pembelian(INT, JSONB, INT, DECIMAL) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_ubah_status_pembelian(INT, VARCHAR, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_pembelian(INT, INT, VARCHAR) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_tambah_log_aktivitas(VARCHAR, TEXT) FROM PUBLIC;
REVOKE ALL ON PROCEDURE sp_hapus_log_lama(INT) FROM PUBLIC;

-- Hak baca view: cabut dari PUBLIC dulu agar hanya role yang berhak bisa SELECT.
REVOKE ALL ON TABLE v_katalog_alat FROM PUBLIC;
REVOKE ALL ON TABLE v_stok_alat FROM PUBLIC;
REVOKE ALL ON TABLE v_riwayat_pembelian FROM PUBLIC;
REVOKE ALL ON TABLE v_alat_terlaris FROM PUBLIC;
REVOKE ALL ON TABLE v_log_aktivitas_terbaru FROM PUBLIC;
REVOKE ALL ON TABLE v_daftar_admin FROM PUBLIC;
REVOKE ALL ON TABLE v_daftar_pelanggan FROM PUBLIC;
REVOKE ALL ON TABLE v_daftar_kategori FROM PUBLIC;
REVOKE ALL ON TABLE v_daftar_alat FROM PUBLIC;
REVOKE ALL ON TABLE v_ringkasan_stok FROM PUBLIC;
REVOKE ALL ON TABLE v_daftar_pembelian FROM PUBLIC;
REVOKE ALL ON TABLE v_detail_pembelian FROM PUBLIC;
REVOKE ALL ON TABLE v_pendapatan_per_kategori FROM PUBLIC;
REVOKE ALL ON TABLE v_penjualan_per_bulan FROM PUBLIC;
REVOKE ALL ON TABLE v_log_aktivitas FROM PUBLIC;

-- Admin boleh mengeksekusi SEMUA procedure tulis.
GRANT EXECUTE ON PROCEDURE sp_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_pelanggan(INT, VARCHAR, VARCHAR, VARCHAR, TEXT, INT, VARCHAR) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_admin(VARCHAR, VARCHAR, VARCHAR, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_admin(INT, VARCHAR, VARCHAR) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_admin(INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_kategori(VARCHAR, TEXT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_kategori(INT, VARCHAR, TEXT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_kategori(INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_alat(INT, VARCHAR, TEXT, DECIMAL, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_alat(INT, INT, VARCHAR, TEXT, DECIMAL) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_alat(INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_stok(INT, INT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_kurangi_stok(INT, INT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_stok(INT, INT, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_stok_batch(JSONB, INT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_checkout_pembelian(INT, JSONB, INT, DECIMAL) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_status_pembelian(INT, VARCHAR, INT, VARCHAR) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_pembelian(INT, INT, VARCHAR) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_tambah_log_aktivitas(VARCHAR, TEXT) TO admin_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_log_lama(INT) TO admin_role;

-- Pelanggan hanya boleh: registrasi/ubah/hapus akun sendiri, checkout, ubah & hapus
-- pembelian milik sendiri. TIDAK boleh menyentuh stok/kategori/alat/admin/log.
GRANT EXECUTE ON PROCEDURE sp_registrasi_pelanggan(VARCHAR, VARCHAR, VARCHAR, VARCHAR, TEXT, INT) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_pelanggan(INT, VARCHAR, VARCHAR, VARCHAR, TEXT, INT, VARCHAR) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_pelanggan(INT, INT, VARCHAR) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE sp_checkout_pembelian(INT, JSONB, INT, DECIMAL) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE sp_ubah_status_pembelian(INT, VARCHAR, INT, VARCHAR) TO pelanggan_role;
GRANT EXECUTE ON PROCEDURE sp_hapus_pembelian(INT, INT, VARCHAR) TO pelanggan_role;

-- Admin boleh baca SEMUA view.
GRANT SELECT ON v_katalog_alat TO admin_role;
GRANT SELECT ON v_stok_alat TO admin_role;
GRANT SELECT ON v_riwayat_pembelian TO admin_role;
GRANT SELECT ON v_alat_terlaris TO admin_role;
GRANT SELECT ON v_log_aktivitas_terbaru TO admin_role;
GRANT SELECT ON v_daftar_admin TO admin_role;
GRANT SELECT ON v_daftar_pelanggan TO admin_role;
GRANT SELECT ON v_daftar_kategori TO admin_role;
GRANT SELECT ON v_daftar_alat TO admin_role;
GRANT SELECT ON v_ringkasan_stok TO admin_role;
GRANT SELECT ON v_daftar_pembelian TO admin_role;
GRANT SELECT ON v_detail_pembelian TO admin_role;
GRANT SELECT ON v_pendapatan_per_kategori TO admin_role;
GRANT SELECT ON v_penjualan_per_bulan TO admin_role;
GRANT SELECT ON v_log_aktivitas TO admin_role;

-- Pelanggan boleh baca katalog & data miliknya; TIDAK boleh baca view admin/stok/log.
GRANT SELECT ON v_katalog_alat TO pelanggan_role;
GRANT SELECT ON v_daftar_kategori TO pelanggan_role;
GRANT SELECT ON v_daftar_alat TO pelanggan_role;
GRANT SELECT ON v_riwayat_pembelian TO pelanggan_role;
GRANT SELECT ON v_daftar_pembelian TO pelanggan_role;
GRANT SELECT ON v_detail_pembelian TO pelanggan_role;
GRANT SELECT ON v_alat_terlaris TO pelanggan_role;
