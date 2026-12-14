# REST API Toko Alat Musik

Manajemen Basis Data (IF2514504) — **Bun**, **TypeScript**, **Express**, and **PostgreSQL** (`PL/pgSQL`).

---
## Getting Started

### Installation
```bash
bun install
```

### Environment
Salin contoh environment, lalu isi `JWT_SECRET`:

```bash
cp .env.example .env
bun -e "console.log(crypto.randomUUID().replaceAll('-', '') + crypto.randomUUID().replaceAll('-', ''))"
```

### Run Database Migrations
```bash
bun run migrate
```

### Start Development Server
```bash
bun dev
```

Server akan aktif di `http://localhost:3000`.

### Koneksi PostgreSQL
| Pengaturan | Nilai |
|---|---|
| Host | `localhost` |
| Port | `5432` |
| Database | `toko_alat_musik` |
| User | `toko_user` |
| Password | `TokoMusik123` |

Eksekusi lewat `psql`:

```powershell
$env:PGPASSWORD="TokoMusik123"
psql -h localhost -p 5432 -U toko_user -d toko_alat_musik
```

> Password ini hanya untuk pengembangan lokal, jangan dipakai di production.

---

## Struktur Proyek
Panduan lengkap ada di [`STRUKTUR.md`](STRUKTUR.md): peta folder, peta file SQL, alur request, dan cara menambah procedure/transaksi/endpoint. Tiap file source dan SQL punya komentar singkat di atas serta petunjuk sederhana di bagian bawah tentang tempat menambah kode.

---
## Task Checklist & Implementation Status

### Modules & API Endpoints
- [x] **Auth Module** (`/api/v1/auth`)
  - [x] `POST /register` – Register customer baru (`name`, `email`, `password`) dan mengembalikan data user
  - [x] `POST /login` – Login & penerbitan token JWT; login baru mencabut sesi lama akun yang sama
  - [x] `GET /profile` – Ambil profil user yang login (name, email, role dari database)
  - [x] `POST /logout` – Menonaktifkan sesi aktif di tabel `user_sessions`
- [x] **Alat Musik Module** (`/api/v1/alat-musik`)
  - [x] `GET /` – Get alat musik aktif (menggunakan view `vw_active_alat_musik`, mendukung filter `?category=`)
  - [x] `GET /:id` – Get detail alat musik by ID (menggunakan function `get_alat_musik_by_id`, menyertakan flag `is_active`)
  - [x] `POST /` – Tambah alat musik baru (Admin only, menggunakan procedure `create_alat_musik`)
  - [x] `PUT /:id` – Update data alat musik termasuk restore via `is_active: true` (Admin only, menggunakan procedure `update_alat_musik`)
  - [x] `DELETE /:id` – Hapus alat musik (Admin only, menggunakan procedure `delete_alat_musik`): **soft delete** (`is_active = FALSE`) jika sudah dipakai di `order_details`, **hard delete** jika belum pernah dipakai
- [x] **Orders Module** (`/api/v1/orders`)
  - [x] `POST /` – Checkout pesanan (Customer only, response berisi `data.order_id`, concurrency control row locking `FOR UPDATE`, validasi stok & JSONB)
  - [x] `GET /` – Ambil daftar pesanan (Admin: semua pesanan via `vw_all_orders`, Customer: pesanan milik sendiri via `get_orders_by_user_id`, menyertakan `customer_name`)
  - [x] `GET /:id` – Ambil detail pesanan by ID (menggunakan function `get_order_by_id`)
  - [x] `DELETE /:id` – Batalkan pesanan & kembalikan stok (menggunakan procedure `process_order_cancel` dengan `FOR UPDATE`)
- [x] **Reports & Analytics Module** (`/api/v1/reports`)
  - [x] `GET /revenue` – Laporan ringkasan pendapatan bulanan (Admin only, via `vw_monthly_revenue_summary`)

---
## SQL Programming & Database Features

### SQL Objects
- [x] **Functions**:
  - `get_total_revenue_by_month(p_year, p_month)`
  - `get_alat_musik_by_id(p_id)`
  - `get_user_with_password_by_email(p_email)`
  - `get_order_by_id(p_order_id)`
  - `get_orders_by_user_id(p_user_id)`
  - `validate_alat_musik_input_required(...)`
  - `validate_alat_musik_input_optional(...)`
  - `validate_user_exists(p_user_id)`
  - `validate_and_get_alat_musik(p_alat_id, p_quantity)`
- [x] **Stored Procedures**:
  - `create_alat_musik(...)`
  - `update_alat_musik(...)`
  - `delete_alat_musik(...)`
  - `register_user(...)`
  - `process_order_checkout(...)`
  - `process_order_cancel(...)`
- [x] **Views**:
  - `vw_all_alat_musik` (semua alat musik, termasuk yang nonaktif)
  - `vw_active_alat_musik` (hanya alat musik aktif untuk katalog publik)
  - `vw_all_orders`
  - `vw_monthly_revenue_summary`
- [x] **Soft Delete & Hard Delete**:
  - `delete_alat_musik` menonaktifkan baris (`is_active = FALSE`) jika alat musik sudah direferensikan `order_details`, sehingga riwayat pesanan tetap aman.
  - Baris dihapus permanen (`DELETE`) hanya jika alat musik belum pernah dipakai di pesanan.
  - Restore dilakukan lewat `update_alat_musik` dengan parameter `p_is_active = TRUE`, atau `PUT /api/v1/alat-musik/:id` dengan body `{ "is_active": true }`.
- [x] **Triggers**:
  - `trigger_set_timestamps_*` (Mengisi `created_at` dan `updated_at` otomatis pada INSERT)
  - `trigger_set_updated_at_*` (Memperbarui `updated_at` otomatis pada UPDATE)
  - `trigger_alat_musik_before_update` (Validasi stok tidak boleh negatif)
- [x] **Role Privileges & Database Security**:
  - Script pembuatan user & grant: [`src/database/migrations/20260831_create_toko_privileges.sql`](src/database/migrations/20260831_create_toko_privileges.sql)
  - User: `toko_user` (Aplikasi/Owner)
  - Role: `admin_role` & `pelanggan_role` (Least Privilege: pembatasan akses tabel langsung dan pemberian akses khusus view & stored procedure)

### Transaction Processing (TCL)
- [x] **Transactions**: Atomisitas transaksi pemesanan (`process_order_checkout`) dan pembatalan pesanan (`process_order_cancel`).
- [x] **Failure and Recovery (ROLLBACK & COMMIT)**: Script demonstrasi transaksi tersedia di [`src/database/transaksi_commit_rollback.sql`](src/database/transaksi_commit_rollback.sql).
- [x] **Concurrency Control**: Penerapan row-level locking (`SELECT ... FOR UPDATE` dan `FOR UPDATE OF alat_musik`) untuk mencegah race condition / lost update saat modifikasi stok barang.
- [x] **JSON / JSONB**: Pemrosesan daftar item checkout dalam format array JSONB `[{"alat_id": 1, "quantity": 2}]`.

---
## Testing via Postman

Pengujian API menggunakan koleksi Postman yang telah disediakan pada folder `toko-alat-musik-api/`:

1. **Import File**:
   - `toko-alat-musik-api/toko-alat-musik-api.postman_collection.json`
   - `toko-alat-musik-api/toko-alat-musik-local.postman_environment.json`
2. **Pilih Environment**:
   - Aktifkan environment **toko-alat-musik Local**.
3. **Autentikasi**:
   - Jalankan **Auth -> Login Admin** (`admin@tokomusik.com` / `admin123`) dan **Auth -> Login Customer** (`budi@tokomusik.com` / `rahasia123`). Urutan bebas karena token disimpan terpisah.
   - Login Admin mengisi `{{adminToken}}`, Login Customer mengisi `{{customerToken}}`, sedangkan `{{token}}` menyimpan sesi login terakhir untuk endpoint bersama seperti Get Profile dan Logout.
   - Setiap akun hanya memiliki satu sesi aktif: login ulang akun yang sama otomatis mencabut token lama. Login akun berbeda (admin vs customer) tidak saling mencabut, sehingga keduanya bisa diuji bersamaan.
4. **Urutan Pengujian**:
   - **RBAC Test** membuktikan customer tidak bisa membuat alat musik, membuka laporan, melihat sesi, atau membaca pesanan customer lain (403).
   - **Alat Musik** dijalankan berurutan: Create -> Update -> Delete (hard delete), lalu Soft Delete -> Restore untuk alat musik yang sudah dipakai pesanan.
   - **Orders** dijalankan berurutan: Order Checkout -> Get My Orders / Get Order Details -> Cancel Order.
5. **Logout**:
   - Jalankan **Cleanup -> Logout** paling akhir setelah semua folder selesai.
   - Request ini mencabut sesi `{{token}}` di database dan membersihkan semua token dari Postman. Sesi akun lain tidak dicabut.
