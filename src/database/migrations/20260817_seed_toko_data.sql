-- ============================================================================
-- FILE   : src/database/migrations/20260817_seed_toko_data.sql
-- TUJUAN : Data awal untuk demo dan pengujian (user, alat musik, order).
-- PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
-- ============================================================================

INSERT INTO alat_musik (name, category, brand, price, stock_quantity)
VALUES
    ('Gitar Akustik Yamaha F310', 'Gitar', 'Yamaha', 1250000, 15),
    ('Gitar Listrik Fender Stratocaster', 'Gitar', 'Fender', 8500000, 8),
    ('Bass Elektrik Ibanez GSR200', 'Bass', 'Ibanez', 3200000, 10),
    ('Drum Set Pearl Export EXX', 'Drum', 'Pearl', 9800000, 5),
    ('Keyboard Roland XPS-30', 'Keyboard', 'Roland', 7500000, 6),
    ('Piano Digital Yamaha CLP-735', 'Piano', 'Yamaha', 21000000, 4),
    ('Amplifier Marshall MG30FX', 'Amplifier', 'Marshall', 2800000, 12),
    ('Microphone Shure SM58', 'Aksesoris', 'Shure', 1650000, 25),
    ('Saxophone Alto Yamaha YAS-280', 'Tiup', 'Yamaha', 14500000, 3),
    ('Biola Akustik Scott Cao STV-017', 'Gesek', 'Scott Cao', 3800000, 7);

INSERT INTO users (name, email, password, role)
VALUES
    ('Admin Toko Musik', 'admin@tokomusik.com', '$2b$04$Vgue4pK4FMJjNM7ZAWxVaOC9RxHpQW2/eAxx0MHTFcRzbSZhB5MaC', 'admin'),
    ('Budi Santoso', 'budi@tokomusik.com', '$2b$04$aWiZeZ2ajguYiPvRKPRZc.rlY8h0vdtcDgtS58JhsZUi025zBQ1lC', 'customer'),
    ('Siti Rahma', 'siti@mail.com', '$2b$04$aWiZeZ2ajguYiPvRKPRZc.rlY8h0vdtcDgtS58JhsZUi025zBQ1lC', 'customer')
ON CONFLICT (email) DO NOTHING;

INSERT INTO orders (user_id, order_date, created_at, updated_at)
VALUES
    (2, '2026-01-15', NOW(), NOW()),
    (2, '2026-02-10', NOW(), NOW()),
    (3, '2026-02-18', NOW(), NOW());

INSERT INTO order_details (order_id, alat_id, quantity, price, created_at, updated_at)
VALUES
    (1, 1, 2, 1250000, NOW(), NOW()),
    (1, 8, 1, 1650000, NOW(), NOW()),
    (2, 3, 1, 3200000, NOW(), NOW()),
    (2, 7, 1, 2800000, NOW(), NOW()),
    (3, 5, 1, 7500000, NOW(), NOW());

-- [TANDA TAMBAH SEED] Tambahkan data seed baru di atas baris ini.
