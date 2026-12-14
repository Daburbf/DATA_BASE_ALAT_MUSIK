# Struktur Proyek & Panduan Menambah Fitur

Dokumen ini menjelaskan **isi tiap folder/file**, **alur request**, dan **di mana harus menaruh kode baru**. Setiap file source/SQL juga punya komentar header `PENANDA STRUKTUR` dan marker `[TANDA TAMBAH ...]` di bagian bawah file.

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
2. Letakkan object baru **di atas marker** `-- [TANDA TAMBAH ...]` pada file tersebut.
3. Kalau membuat file migrasi baru, daftarkan di `src/database/migrate.ts` sesuai urutan dependency.
4. Tambahkan grant/execute di `20260831_create_toko_privileges.sql` kalau object dipakai role non-owner.
5. Panggil dari repository terkait, lalu jalankan `bun run migrate` dan testing.

Contoh kerangka procedure dengan transaksi:

```sql
CREATE OR REPLACE PROCEDURE nama_procedure_baru(
    p_input INT,
    INOUT p_hasil VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_input IS NULL THEN
        ROLLBACK;
        RAISE EXCEPTION 'Input tidak boleh NULL';
    END IF;

    -- tulis perubahan data di sini

    COMMIT;
    p_hasil := 'Berhasil';
END;
$$;
```

Contoh transaksi manual di SQL client:

```sql
BEGIN;
-- beberapa query yang harus sukses semua
COMMIT;
-- kalau ada error: ROLLBACK;
```

> Catatan: `bun run migrate` menjalankan `DROP SCHEMA public CASCADE`, jadi semua object dan data akan dibuat ulang dari file migrasi + seed.

## Cara Menambah Endpoint

Urutan yang disarankan:

1. **Model** — tambah schema Zod di `src/models/`.
2. **Repository** — tambah function query/procedure di `src/repositories/`.
3. **Service** — tambah logika bisnis/ownership di `src/services/`.
4. **Controller** — validasi request dan susun response di `src/controllers/`.
5. **Route** — daftarkan endpoint + middleware di `src/routes/`.
6. Kalau modul baru, daftarkan router di `src/routes/index.ts`.
7. Tambah request + test assertion di collection Postman.

## Koneksi PostgreSQL (Lokal)

| Pengaturan | Nilai |
|---|---|
| Host | `localhost` |
| Port | `5432` |
| Database | `toko_alat_musik` |
| User | `toko_user` |
| Password | `TokoMusik123` |

Contoh eksekusi lewat `psql`:

```powershell
$env:PGPASSWORD="TokoMusik123"
psql -h localhost -p 5432 -U toko_user -d toko_alat_musik
```

Kalau database/role belum ada, jalankan sebagai superuser PostgreSQL:

```sql
CREATE USER toko_user WITH PASSWORD 'TokoMusik123';
CREATE DATABASE toko_alat_musik OWNER toko_user;
```

File `.env` (tidak ikut di-push) harus berisi:

```env
PORT=3000
DB_HOST=localhost
DB_PORT=5432
DB_USER=toko_user
DB_PASSWORD=TokoMusik123
DB_NAME=toko_alat_musik
JWT_SECRET=isi_random_hex_64_karakter
```

> Password di atas hanya untuk pengembangan lokal. Jangan pakai password yang sama di production.

## Testing

```bash
bun run migrate      # reset schema + seed
bun run typecheck    # cek TypeScript
bun dev              # jalankan server
```

Uji seluruh collection Postman dari terminal:

```bash
bunx newman run "toko-alat-musik-api/toko-alat-musik-api.postman_collection.json" \
  -e "toko-alat-musik-api/toko-alat-musik-local.postman_environment.json"
```

Sesudah testing, jalankan `bun run migrate` lagi kalau ingin mengembalikan database ke kondisi seed.

## Daftar Penanda

Cari komentar berikut untuk tahu titik ekstensi:

- `[TANDA TAMBAH GLOBAL]` — middleware/router global di `src/app.ts`
- `[TANDA TAMBAH MODUL]` — router modul baru di `src/routes/index.ts`
- `[TANDA TAMBAH ROUTE ...]` — endpoint baru di file route
- `[TANDA TAMBAH CONTROLLER ...]` — handler baru
- `[TANDA TAMBAH SERVICE ...]` — logika bisnis baru
- `[TANDA TAMBAH QUERY ...]` — query/procedure baru
- `[TANDA TAMBAH MODEL ...]` — schema/tipe baru
- `[TANDA TAMBAH MIDDLEWARE ...]` — middleware/aturan baru
- `[TANDA TAMBAH TABEL/INDEX]`, `[TANDA TAMBAH PROCEDURE ...]`, `[TANDA TAMBAH TRANSAKSI]`, `[TANDA TAMBAH VIEW]`, `[TANDA TAMBAH TRIGGER]`, `[TANDA TAMBAH GRANT]` — object database baru
