# REST API Toko Alat Musik

Manajemen Basis Data (IF2514504) — **Bun**, **TypeScript**, **Express**, and **PostgreSQL** (`PL/pgSQL`).

---
## Getting Started

### Installation
```bash
bun install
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

---
## Task Checklist & Implementation Status

### Modules & API Endpoints
- [x] **Auth Module** (`/api/v1/auth`)
  - [x] `POST /register` – Register customer baru
  - [x] `POST /login` – Login & penerbitan token JWT
  - [x] `GET /profile` – Ambil data profil user yang login
- [x] **Alat Musik Module** (`/api/v1/alat-musik`)
  - [x] `GET /` – Get alat musik (menggunakan view `vw_all_alat_musik`, mendukung filter `?category=`)
  - [x] `GET /:id` – Get detail alat musik by ID (menggunakan function `get_alat_musik_by_id`)
  - [x] `POST /` – Tambah alat musik baru (Admin only, menggunakan procedure `create_alat_musik`)
  - [x] `PUT /:id` – Update data alat musik (Admin only, menggunakan procedure `update_alat_musik`)
  - [x] `DELETE /:id` – Hapus alat musik (Admin only, menggunakan procedure `delete_alat_musik`)
- [x] **Orders Module** (`/api/v1/orders`)
  - [x] `POST /` – Checkout pesanan (Customer only, concurrency control row locking `FOR UPDATE`, validasi stok & JSONB)
  - [x] `GET /` – Ambil daftar pesanan (Admin: semua pesanan via `vw_all_orders`, Customer: pesanan milik sendiri via `get_orders_by_user_id`)
  - [x] `GET /:id` – Ambil detail pesanan by ID (menggunakan function `get_order_by_id`)
  - [x] `DELETE /:id` – Batalkan pesanan & kembalikan stok (menggunakan procedure `process_order_cancel` dengan `FOR UPDATE`)
- [x] **Reports & Analytics Module** (`/api/v1/reports`)
  - [x] `GET /revenue` – Laporan ringkasan pendapatan bulanan (Admin only, via `vw_monthly_revenue_summary`)
  - [x] `GET /top-selling` – Laporan 5 alat musik terlaris (via `vw_top_selling_alat_musik`)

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
  - `vw_all_alat_musik`
  - `vw_all_orders`
  - `vw_monthly_revenue_summary`
  - `vw_top_selling_alat_musik`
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
3. **Autentikasi Otomatis**:
   - Jalankan request **Auth -> Login Admin** (`admin@tokomusik.com` / `admin123`) untuk menguji role admin.
   - Jalankan request **Auth -> Login Customer** (`budi@tokomusik.com` / `rahasia123`) untuk menguji role customer.
   - Script Tests pada request login akan secara otomatis mengisi variable `{{token}}` untuk semua request berikutnya.
