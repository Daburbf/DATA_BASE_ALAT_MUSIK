-- Backend hanya boleh memanggil FUNCTION / PROCEDURE.
-- File ini membungkus seluruh akses tabel & view yang sebelumnya dilakukan
-- langsung dari repository menjadi FUNCTION, sehingga kode aplikasi cukup:
--   SELECT * FROM fn_* / SELECT fn_* / CALL sp_*
-- tanpa SELECT/INSERT/UPDATE/DELETE ke tabel atau view.

-- ============================ KATEGORI ============================

CREATE OR REPLACE FUNCTION fn_daftar_kategori()
RETURNS TABLE (
    id INT,
    nama_kategori VARCHAR,
    deskripsi TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT k.id, k.nama_kategori, k.deskripsi, k.created_at
    FROM kategori k
    ORDER BY k.id DESC;
$$;

CREATE OR REPLACE FUNCTION fn_daftar_kategori_agregat()
RETURNS TABLE (
    id INT,
    nama_kategori VARCHAR,
    deskripsi TEXT,
    created_at TIMESTAMPTZ,
    jumlah_alat INT,
    total_stok INT
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.id, v.nama_kategori, v.deskripsi, v.created_at, v.jumlah_alat, v.total_stok
    FROM v_daftar_kategori v;
$$;

CREATE OR REPLACE FUNCTION fn_tambah_kategori(p_nama VARCHAR, p_deskripsi TEXT)
RETURNS TABLE (
    id INT,
    nama_kategori VARCHAR,
    deskripsi TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    INSERT INTO kategori (nama_kategori, deskripsi)
    VALUES (trim(p_nama), NULLIF(p_deskripsi, ''))
    RETURNING kategori.id, kategori.nama_kategori, kategori.deskripsi, kategori.created_at;
$$;

CREATE OR REPLACE FUNCTION fn_ubah_kategori(p_id INT, p_nama VARCHAR, p_deskripsi TEXT)
RETURNS TABLE (
    id INT,
    nama_kategori VARCHAR,
    deskripsi TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    UPDATE kategori AS k
    SET nama_kategori = trim(p_nama),
        deskripsi = NULLIF(p_deskripsi, '')
    WHERE k.id = p_id
    RETURNING k.id, k.nama_kategori, k.deskripsi, k.created_at;
$$;

CREATE OR REPLACE FUNCTION fn_hapus_kategori(p_id INT)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    WITH d AS (
        DELETE FROM kategori AS k WHERE k.id = p_id RETURNING 1
    )
    SELECT EXISTS (SELECT 1 FROM d);
$$;

-- ============================ ALAT MUSIK ============================

CREATE OR REPLACE FUNCTION fn_katalog_alat(p_kategori_id INT DEFAULT NULL)
RETURNS TABLE (
    alat_id INT,
    nama_alat VARCHAR,
    deskripsi TEXT,
    harga DECIMAL,
    kategori_id INT,
    nama_kategori VARCHAR,
    jumlah_stok INT
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.alat_id, v.nama_alat, v.deskripsi, v.harga, v.kategori_id, v.nama_kategori, v.jumlah_stok
    FROM v_katalog_alat v
    WHERE (p_kategori_id IS NULL OR v.kategori_id = p_kategori_id);
$$;

CREATE OR REPLACE FUNCTION fn_detail_alat(p_alat_id INT)
RETURNS TABLE (
    alat_id INT,
    nama_alat VARCHAR,
    deskripsi TEXT,
    harga DECIMAL,
    kategori_id INT,
    nama_kategori VARCHAR,
    jumlah_stok INT
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.alat_id, v.nama_alat, v.deskripsi, v.harga, v.kategori_id, v.nama_kategori, v.jumlah_stok
    FROM v_katalog_alat v
    WHERE v.alat_id = p_alat_id;
$$;

CREATE OR REPLACE FUNCTION fn_daftar_alat(p_kategori_id INT DEFAULT NULL)
RETURNS TABLE (
    alat_id INT,
    nama_alat VARCHAR,
    deskripsi TEXT,
    harga DECIMAL,
    kategori_id INT,
    nama_kategori VARCHAR,
    jumlah_stok INT,
    stok_id INT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.alat_id, v.nama_alat, v.deskripsi, v.harga, v.kategori_id, v.nama_kategori,
           v.jumlah_stok, v.stok_id, v.created_at
    FROM v_daftar_alat v
    WHERE (p_kategori_id IS NULL OR v.kategori_id = p_kategori_id);
$$;

CREATE OR REPLACE FUNCTION fn_tambah_alat(
    p_kategori_id INT,
    p_nama_alat VARCHAR,
    p_deskripsi TEXT,
    p_harga DECIMAL
)
RETURNS INT
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    INSERT INTO alat_musik (kategori_id, nama_alat, deskripsi, harga)
    VALUES (p_kategori_id, trim(p_nama_alat), NULLIF(p_deskripsi, ''), p_harga)
    RETURNING id;
$$;

CREATE OR REPLACE FUNCTION fn_ubah_alat(
    p_id INT,
    p_kategori_id INT,
    p_nama_alat VARCHAR,
    p_deskripsi TEXT,
    p_harga DECIMAL
)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    WITH u AS (
        UPDATE alat_musik AS a
        SET kategori_id = p_kategori_id,
            nama_alat = trim(p_nama_alat),
            deskripsi = NULLIF(p_deskripsi, ''),
            harga = p_harga
        WHERE a.id = p_id
        RETURNING 1
    )
    SELECT EXISTS (SELECT 1 FROM u);
$$;

CREATE OR REPLACE FUNCTION fn_hapus_alat(p_id INT)
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    WITH d AS (
        DELETE FROM alat_musik AS a WHERE a.id = p_id RETURNING 1
    )
    SELECT EXISTS (SELECT 1 FROM d);
$$;

-- ============================ STOK (baca via function) ============================

CREATE OR REPLACE FUNCTION fn_daftar_stok()
RETURNS TABLE (
    stok_id INT,
    alat_id INT,
    nama_alat VARCHAR,
    jumlah INT,
    nama_admin VARCHAR,
    updated_at TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.stok_id, v.alat_id, v.nama_alat, v.jumlah, v.nama_admin, v.updated_at
    FROM v_stok_alat v;
$$;

CREATE OR REPLACE FUNCTION fn_ringkasan_stok()
RETURNS TABLE (
    total_alat INT,
    total_unit INT,
    stok_kosong INT,
    stok_menipis INT
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.total_alat, v.total_unit, v.stok_kosong, v.stok_menipis
    FROM v_ringkasan_stok v;
$$;

-- ============================ PEMBELIAN (baca via function) ============================

CREATE OR REPLACE FUNCTION fn_riwayat_pembelian(p_pelanggan_id INT DEFAULT NULL)
RETURNS TABLE (
    pembelian_id INT,
    pelanggan_id INT,
    nama_pelanggan VARCHAR,
    status VARCHAR,
    total DECIMAL,
    tanggal_pembelian TIMESTAMPTZ,
    rincian JSONB
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.pembelian_id, v.pelanggan_id, v.nama_pelanggan, v.status, v.total,
           v.tanggal_pembelian, v.rincian
    FROM v_riwayat_pembelian v
    WHERE (p_pelanggan_id IS NULL OR v.pelanggan_id = p_pelanggan_id);
$$;

CREATE OR REPLACE FUNCTION fn_daftar_pembelian(p_pelanggan_id INT DEFAULT NULL)
RETURNS TABLE (
    pembelian_id INT,
    pelanggan_id INT,
    nama_pelanggan VARCHAR,
    email_pelanggan VARCHAR,
    status VARCHAR,
    total DECIMAL,
    jumlah_item INT,
    tanggal_pembelian TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.pembelian_id, v.pelanggan_id, v.nama_pelanggan, v.email_pelanggan, v.status,
           v.total, v.jumlah_item, v.tanggal_pembelian
    FROM v_daftar_pembelian v
    WHERE (p_pelanggan_id IS NULL OR v.pelanggan_id = p_pelanggan_id);
$$;

CREATE OR REPLACE FUNCTION fn_detail_pembelian(
    p_pembelian_id INT DEFAULT NULL,
    p_pelanggan_id INT DEFAULT NULL
)
RETURNS TABLE (
    detail_id INT,
    pembelian_id INT,
    pelanggan_id INT,
    nama_pelanggan VARCHAR,
    alat_id INT,
    nama_alat VARCHAR,
    nama_kategori VARCHAR,
    jumlah INT,
    harga_satuan DECIMAL,
    subtotal DECIMAL,
    status_pembelian VARCHAR,
    tanggal_pembelian TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.detail_id, v.pembelian_id, v.pelanggan_id, v.nama_pelanggan, v.alat_id,
           v.nama_alat, v.nama_kategori, v.jumlah, v.harga_satuan, v.subtotal,
           v.status_pembelian, v.tanggal_pembelian
    FROM v_detail_pembelian v
    WHERE (p_pembelian_id IS NULL OR v.pembelian_id = p_pembelian_id)
      AND (p_pelanggan_id IS NULL OR v.pelanggan_id = p_pelanggan_id);
$$;

-- ============================ LAPORAN (baca via function) ============================

CREATE OR REPLACE FUNCTION fn_daftar_alat_terlaris()
RETURNS TABLE (
    alat_id INT,
    nama_alat VARCHAR,
    total_terjual INT,
    total_pendapatan DECIMAL
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.alat_id, v.nama_alat, v.total_terjual, v.total_pendapatan
    FROM v_alat_terlaris v;
$$;

CREATE OR REPLACE FUNCTION fn_log_aktivitas_terbaru()
RETURNS TABLE (
    log_id INT,
    sumber_event VARCHAR,
    keterangan TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.log_id, v.sumber_event, v.keterangan, v.created_at
    FROM v_log_aktivitas_terbaru v;
$$;

CREATE OR REPLACE FUNCTION fn_pendapatan_per_kategori()
RETURNS TABLE (
    kategori_id INT,
    nama_kategori VARCHAR,
    jumlah_transaksi INT,
    total_terjual INT,
    total_pendapatan DECIMAL
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.kategori_id, v.nama_kategori, v.jumlah_transaksi, v.total_terjual, v.total_pendapatan
    FROM v_pendapatan_per_kategori v;
$$;

CREATE OR REPLACE FUNCTION fn_penjualan_per_bulan(p_tahun INT DEFAULT NULL)
RETURNS TABLE (
    tahun INT,
    bulan INT,
    jumlah_transaksi INT,
    jumlah_item INT,
    pendapatan DECIMAL
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.tahun, v.bulan, v.jumlah_transaksi, v.jumlah_item, v.pendapatan
    FROM v_penjualan_per_bulan v
    WHERE (p_tahun IS NULL OR v.tahun = p_tahun);
$$;

CREATE OR REPLACE FUNCTION fn_daftar_log_aktivitas(
    p_sumber VARCHAR DEFAULT NULL,
    p_limit INT DEFAULT 100
)
RETURNS TABLE (
    log_id INT,
    sumber_event VARCHAR,
    keterangan TEXT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.log_id, v.sumber_event, v.keterangan, v.created_at
    FROM v_log_aktivitas v
    WHERE (p_sumber IS NULL OR v.sumber_event = p_sumber)
    ORDER BY v.log_id DESC
    LIMIT LEAST(GREATEST(COALESCE(p_limit, 100), 1), 500);
$$;

-- ============================ AUTH (daftar via function) ============================

CREATE OR REPLACE FUNCTION fn_daftar_admin()
RETURNS TABLE (
    admin_id INT,
    nama VARCHAR,
    email VARCHAR,
    created_at TIMESTAMPTZ
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.admin_id, v.nama, v.email, v.created_at
    FROM v_daftar_admin v;
$$;

CREATE OR REPLACE FUNCTION fn_daftar_pelanggan()
RETURNS TABLE (
    pelanggan_id INT,
    nama VARCHAR,
    email VARCHAR,
    telepon VARCHAR,
    alamat TEXT,
    created_at TIMESTAMPTZ,
    jumlah_pembelian INT,
    total_belanja DECIMAL
)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT v.pelanggan_id, v.nama, v.email, v.telepon, v.alamat, v.created_at,
           v.jumlah_pembelian, v.total_belanja
    FROM v_daftar_pelanggan v;
$$;

-- ============================ PRIVILEGE ============================
-- Function baru otomatis bisa di-EXECUTE oleh PUBLIC, jadi cabut dulu lalu
-- berikan hanya ke role yang berhak (aplikasi konek sebagai owner sehingga
-- tetap bisa memanggil semuanya).

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO admin_role;

GRANT EXECUTE ON FUNCTION fn_daftar_kategori() TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_daftar_kategori_agregat() TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_katalog_alat(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_detail_alat(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_daftar_alat(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_riwayat_pembelian(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_daftar_pembelian(INT) TO pelanggan_role;
GRANT EXECUTE ON FUNCTION fn_detail_pembelian(INT, INT) TO pelanggan_role;
