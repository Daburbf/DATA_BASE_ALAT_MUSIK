# Struktur Proyek & Panduan Menambah Fitur

Dokumen ini menjelaskan **isi tiap folder/file**, **alur request**, dan **di mana harus menaruh kode baru**. Tiap file source/SQL punya komentar singkat di atas dan petunjuk sederhana di bawah tentang tempat menambah kode.

## Alur Request

```
HTTP Request
  -> routes/          (menentukan URL + middleware)
  -> middlewares/     (auth JWT, RBAC role, error handler)
  -> controllers/     (validasi body/param, bentuk response JSON)
  -> services/        (aturan bisnis, cek kepemilikan data)
  -> repositories/    (query ke PostgreSQL)
  -> database/        (function, procedure, view, trigger)
```

## Peta Folder

| Folder | Isi | Kalau mau menambah |
|---|---|---|
| `src/routes/` | Daftar endpoint per modul dan pemasangan middleware | Tambah route di file modul, lalu daftarkan handler-nya |
| `src/controllers/` | Validasi request dan response JSON | Tambah handler, panggil service |
| `src/services/` | Logika bisnis dan pengecekan akses | Tambah function service |
| `src/repositories/` | Pemanggilan SQL/function/procedure | Tambah query atau pemanggilan procedure |
| `src/models/` | Schema Zod + tipe TypeScript | Tambah schema validasi/tipe |
| `src/middlewares/` | Auth, RBAC, dan mapping error | Tambah middleware atau aturan role |
| `src/database/` | Koneksi, migrasi, object SQL | Lihat tabel SQL di bawah |
| `toko-alat-musik-api/` | Collection + environment Postman | Tambah request dan test assertion |

## Peta File SQL

| File | Isi |
|---|---|
| `20260817_create_toko_schema.sql` | Tabel `users`, `alat_musik`, `orders`, `order_details`, `user_sessions`, enum, relasi, index |
| `20260817_seed_toko_data.sql` | Data awal user, alat musik, order, dan order detail |
| `20260817_create_toko_function.sql` | Function `get_total_revenue_by_month` |
| `20260817_create_alat_musik_procedure_function.sql` | Function baca alat musik + procedure create/update/delete/restore |
| `20260819_create_users_procedure_function.sql` | Procedure register, session login/logout, function user/session |
| `20260824_create_orders_procedure_function.sql` | Function order + procedure checkout/cancel (transaksi + row locking) |
| `20260825_create_toko_triggers.sql` | Trigger timestamp otomatis dan validasi stok |
| `20260827_create_toko_views.sql` | View katalog, order, laporan, detail order, dan sesi |
| `20260831_create_toko_privileges.sql` | Role database, grant/revoke, default privileges |
| `transaksi_commit_rollback.sql` | Demo manual COMMIT/ROLLBACK dan `FOR UPDATE` (tidak dijalankan otomatis) |

## Cara Menambah Procedure / Function / Transaksi

1. Pilih file SQL sesuai modul (lihat tabel di atas).
2. Letakkan object baru di atas komentar petunjuk di bagian bawah file, misalnya `-- Mau tambah procedure atau transaksi pesanan? Taruh di sini.`
3. Kalau membuat file migrasi baru, daftarkan di `src/database/migrate.ts` sesuai urutan dependency.
4. Tambahkan grant/execute di `20260831_create_toko_privileges.sql` kalau object dipakai role non-owner.
5. Panggil dari repository terkait, lalu jalankan `bun run migrate` dan testing.

Prosedur dengan SECURITY DEFINER memakai transaksi pemanggil. RAISE EXCEPTION menggagalkan perubahan dalam CALL. Lihat transaksi_commit_rollback.sql untuk latihan manual.

## Cara Menambah Endpoint

Urutan yang disarankan:

1. **Model** — tambah schema Zod di `src/models/`.
2. **Repository** — tambah function query/procedure di `src/repositories/`.
3. **Service** — tambah logika bisnis/ownership di `src/services/`.
4. **Controller** — validasi request dan susun response di `src/controllers/`.
5. **Route** — daftarkan endpoint + middleware di `src/routes/`.
6. Kalau modul baru, daftarkan router di `src/routes/index.ts`.
7. Tambah request + test assertion di collection Postman.

## Koneksi dan pengujian

Ikuti [panduan instalasi](README.md). Setup awal memakai setup_roles.sql. Koneksi API dipisah di pools.ts. Migrasi 20261214_order_history.sql menyiapkan status, relasi dan indeks unik sebelum view dibuat. Urutan sebenarnya ada di migrate.ts.

Untuk uji integrasi, siapkan database khusus bernama toko_test milik toko_user pada server yang sudah memiliki ketiga login. Pakai data contoh saja. Pengujian membuat akun dan pesanan, membutuhkan port 35129 dan mengubah data pada database uji.

```powershell
$env:DB_NAME = 'toko_test'
bun run migrate
bun tests/orders.integration.ts
Remove-Item Env:DB_NAME
```
