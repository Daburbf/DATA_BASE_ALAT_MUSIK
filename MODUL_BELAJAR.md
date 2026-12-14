# 🎸 Cheat Sheet & Panduan Presentasi Jalur Langit MBD — Toko Alat Musik

> **Semangat buat jalur langitnya!**  
> Kuncinya bukan hafal syntax kata per kata, tapi paham **3 hal utama**:
> 1. **Alur aplikasi & alur data di Postman** (siapa klik apa, ID-nya dapat dari mana).
> 2. **Kenapa kodenya dibagi per layer** (Route → Middleware → Controller → Service → Repository → Database).
> 3. **Kenapa aturan datanya ditaruh di PostgreSQL** (View, Function, Stored Procedure, Trigger, Transaction, Privilege).

---

## 1. Fundamental Alur Data & Endpoint di Postman

Aplikasi ini adalah **REST API Toko Alat Musik** (Stack: **Bun + Express.js + TypeScript + PostgreSQL**).  
Base URL lokal: `http://localhost:3000/api/v1`

Bayangkan toko alat musik beneran — cuma bedanya kita ngetes semua aksi lewat **Postman**. Ada **3 Aktor** (kalau di demo cukup fokus ke 2 aktor utama yang login: **Customer** dan **Admin**):

### Aktor 1: Pengunjung (Belum Login / Publik)
- `GET /api/v1/alat-musik` → Lihat daftar alat musik yang aktif (`is_active = TRUE`). Bisa tambah filter kategori: `?category=Gitar`.
- `GET /api/v1/alat-musik/:id` → Klik salah satu alat musik untuk lihat detail harga & stoknya.
- `POST /api/v1/auth/register` → Daftar akun baru (otomatis dapat role `customer`).
- `POST /api/v1/auth/login` → Login pakai email & password → **dapat JWT Token** untuk dipakai di header `Authorization: Bearer <token>`.

### Aktor 2: Pelanggan / Customer (Login pakai token `customer`)
- `GET /api/v1/auth/profile` → Cek profil sendiri dari sesi yang aktif.
- `POST /api/v1/orders` → **Checkout / beli barang**. Kirim daftar `alat_id` dan `quantity` lewat JSON Body. Stok otomatis kepotong & status order jadi `pending`.
- `GET /api/v1/orders` → Lihat riwayat pesanan **milik sendiri saja** (tidak bisa lihat pesanan orang lain).
- `GET /api/v1/orders/:id` → Lihat detail nota (item apa saja, harga saat beli, subtotal).
- `DELETE /api/v1/orders/:id` → **Batalkan pesanan** (`cancel`). Status berubah jadi `cancelled` dan **stok otomatis balik lagi ke gudang**.
- `POST /api/v1/auth/logout` → Keluar / matikan sesi token aktif.

### Aktor 3: Admin / Pemilik Toko (Login pakai token `admin`)
- `POST /api/v1/alat-musik` → Tambah produk alat musik baru ke katalog.
- `PUT /api/v1/alat-musik/:id` → Edit data produk (harga, stok, atau aktifkan lagi produk dengan `is_active: true`).
- `DELETE /api/v1/alat-musik/:id` → Hapus produk (otomatis **Soft Delete** kalau pernah dibeli, atau **Hard Delete** kalau belum pernah dipakai di order).
- `GET /api/v1/orders` & `GET /api/v1/orders/:id` → Bisa melihat **semua pesanan** dari seluruh customer.
- `PATCH /api/v1/orders/:id/complete` → Tandai pesanan `pending` menjadi `completed` (baru setelah `completed`, uangnya masuk laporan pendapatan!).
- `DELETE /api/v1/orders/:id` → Admin juga bisa membantu membatalkan pesanan customer.
- `GET /api/v1/reports/revenue` → Lihat rekap laporan pendapatan bulanan (`total_orders`, `unique_customers`, `total_items_sold`, `total_revenue`, `avg_order_value`).
- `GET /api/v1/auth/sessions` → Audit daftar sesi login semua user.

---

> ### ⚠️ JEBAKAN DOSEN (PAK BOWO) PAS DEMO POSTMAN!
> Saat kamu lagi ngetes endpoint seperti `POST /orders`, `GET /orders/5`, atau `PATCH /orders/5/complete`, dosen sering banget nanya:
> **"Dapat angka ID alat musik / ID order ini dari mana?"** atau **"Dapat data ini dari mana?"**
>
> ❌ **JANGAN PERNAH JAWAB:** *"Dari tabel database / pgAdmin, Pak!"* (Ini jawaban jebakan! User aplikasi di dunia nyata kan nggak buka database!)
>
> ✅ **JAWABAN YANG BENAR:**
> - **Untuk `alat_id` saat checkout:** *"Dapat dari response JSON endpoint `GET /api/v1/alat-musik` yang baru kita panggil sebelumnya, Pak."*
> - **Untuk `order_id` saat cek detail / complete / cancel:** *"Dapat dari response body (`data.order_id`) hasil `POST /api/v1/orders` yang baru kita eksekusi tadi, Pak."*
> - **Untuk `user_id` saat checkout:** *"User tidak kirim `user_id` di body, Pak. Server ambil otomatis dari JWT Token yang aktif di header `Authorization` lewat middleware `authenticate` dan dicek ulang di database lewat fungsi `order_actor(token)`."*

---

## 2. Bedah Kode Express.js + Bun (Alur Request per Layer)

### Apa Itu **Bun** dan Fungsinya di Proyek Ini?
Kalau dosen nanya **"Kenapa pakai Bun, bukan Node.js? Fungsinya Bun di sini buat apa?"**, jawab santai:  
**Bun** adalah **JavaScript/TypeScript Runtime sekaligus Package Manager** (pengganti **Node.js + npm** yang jauh lebih cepat dan serba bawaan). Di proyek ini, Bun punya **4 fungsi utama**:
1. **Menjalankan kode TypeScript langsung & baca `.env` otomatis** — tidak perlu compile `.ts` ke `.js` manual dan tidak perlu install `dotenv`.
2. **Package Manager & Script Runner** (pengganti `npm`):
   - `bun install` → unduh library di `package.json` (`express`, `zod`, `jose`).
   - `bun dev` → jalankan server Express (`src/app.ts`) dengan `--hot` (auto-reload saat kode diubah).
   - `bun run migrate` → jalankan `src/database/migrate.ts` untuk eksekusi semua file SQL migrasi.
   - `bun run typecheck` → cek kesalahan tipe TypeScript (`tsc --noEmit`).
3. **Koneksi PostgreSQL bawaan (`import { SQL } from "bun"` di `src/database/db.ts`)** — tidak perlu install driver `pg` terpisah, dan query pakai template `` sql`... ${param}` `` otomatis menjadi *parameterized query* (aman dari **SQL Injection**).
4. **Enkripsi Password bawaan (`Bun.password.hash` & `Bun.password.verify` di `src/services/auth.service.ts`)** — hash password pakai **bcrypt** saat register & verifikasi saat login.

Kalau dosen minta buka VS Code dan tunjukkan kodenya, ingat peta jalan ini dari atas ke bawah:

```text
Postman (HTTP Request)
  └─▶ 1. Routes       (src/routes/*.route.ts)        → Peta alamat URL & HTTP Method
  └─▶ 2. Middlewares  (src/middlewares/*.ts)         → Satpam: cek JWT token & cek Role (RBAC)
  └─▶ 3. Controllers  (src/controllers/*.ts)         → Terima req, validasi input (Zod), kirim res JSON
  └─▶ 4. Services     (src/services/*.ts)            → Aturan bisnis aplikasi (misal: cek NotFound)
  └─▶ 5. Repositories (src/repositories/*.ts)        → Pilih koneksi DB & panggil SQL / View / Procedure
  └─▶ 6. PostgreSQL   (src/database/migrations/*.sql)→ Inti MBD: Tabel, View, Function, Procedure, Trigger
```

### Penjelasan Singkat Tiap Layer (Biar Gampang Dijelasin)

| Layer | File Contoh | Analogi | Tugas Utama |
|---|---|---|---|
| **Routes** | `src/routes/orders.route.ts` | **Peta Alamat** | Mencocokkan HTTP Method (`GET`, `POST`, `PUT`, `PATCH`, `DELETE`) + URL ke fungsi Controller, sambil pasang Middleware. |
| **Middleware** | `auth.middleware.ts`, `rbac.middleware.ts` | **Satpam Pintu** | `authenticate` cek JWT valid & sesi masih aktif di tabel `user_sessions`. `authorize("admin")` cek apakah role-nya boleh masuk. |
| **Model / DTO** | `src/models/orders.model.ts` | **Cetakan / Formulir** | Berisi tipe TypeScript (DTO) & schema validasi **Zod** (misal: `quantity` wajib angka bulat minimal 1, tidak boleh minus). |
| **Controller** | `src/controllers/orders.controller.ts` | **Resepsionis** | Ambil input dari `req.params` (URL), `req.body` (JSON), `req.query` (`?category=...`), validasi pakai Zod, panggil Service, lalu balas dengan HTTP Status Code (`200`, `201`, `400`, dll). |
| **Service** | `src/services/orders.service.ts` | **Manajer Logika** | Menjembatani Controller dan Repository, mengatur keputusan aplikasi (contoh: kalau data kosong lempar `NotFoundError` → HTTP 404). |
| **Repository** | `src/repositories/orders.repository.ts` | **Kurir Gudang** | Satu-satunya tempat yang bicara ke PostgreSQL. Memilih pool koneksi (`customerSql`, `adminSql`, atau `authSql`), lalu memanggil `SELECT` View/Function atau `CALL` Stored Procedure. |
| **Error Handler** | `src/middlewares/error.middleware.ts` | **Penerjemah Error** | Menangkap error PostgreSQL (`23505` duplikat, `23503` masih dipakai FK, `P0409` konflik, `P0001` `RAISE EXCEPTION`) dan mengubahnya jadi JSON error rapi (`400`, `401`, `404`, `409`). |

### Contoh Nyata di Kode Kita (`orders`)
```ts
// 1. ROUTE (src/routes/orders.route.ts) — Peta URL + Satpam
router.post("/", authenticate, authorize("customer"), checkoutOrderHandler);
router.patch("/:id/complete", authenticate, authorize("admin"), completeOrderHandler);
router.delete("/:id", authenticate, cancelOrderHandler);

// 2. CONTROLLER (src/controllers/orders.controller.ts) — Validasi & Response
export const checkoutOrderHandler = asyncHandler(async (req, res) => {
  const result = createOrderSchema.safeParse(req.body);       // validasi Zod
  if (!result.success) throw new ValidationError("Invalid order data");
  const id = await checkoutOrder(session(req).token, result.data);
  res.status(201).json({ success: true, message: "Checkout successful", data: { order_id: id, status: "pending" } });
});

// 3. REPOSITORY (src/repositories/orders.repository.ts) — Panggil Stored Procedure
export async function checkoutOrder(token: string, data: CreateOrderDto) {
  const [order] = await customerSql<{ p_order_id: number }[]>`
    CALL process_order_checkout(${token}, ${data.items}::jsonb, NULL)
  `;
  return order!.p_order_id;
}
```

### Beda `SELECT` Tabel Biasa vs `SELECT VIEW`
Kalau dosen nanya: **"Kenapa pakai VIEW, nggak langsung `SELECT` JOIN di Express saja?"**
- **SELECT Biasa:** Backend Express harus menulis query `JOIN` panjang + `SUM` + `GROUP BY` berulang-ulang di banyak file. Rawan typo dan membocorkan struktur tabel asli (seperti kolom `password`).
- **SELECT VIEW (dibungkus Function `SECURITY DEFINER`):** Query rumitnya dibungkus jadi **tabel virtual** di PostgreSQL (`20260827_create_toko_views.sql`), lalu dipanggil lewat **Function `SECURITY DEFINER`** seperti `SELECT * FROM list_active_alat_musik(NULL)` atau `SELECT * FROM list_monthly_revenue_summary()`. Kodenya bersih, struktur tabel & view internal tetap tersembunyi, dan role aplikasi **tidak perlu `GRANT SELECT` sama sekali** (cukup `GRANT EXECUTE`)!

**6 View yang Ada di Proyek Ini:**
1. `vw_all_alat_musik` → Semua alat musik (aktif & nonaktif, untuk audit admin).
2. `vw_active_alat_musik` → Hanya yang `is_active = TRUE` (etalase publik).
3. `vw_all_orders` → Ringkasan pesanan (`orders` INNER JOIN `users` LEFT JOIN `order_details`) + total item & total harga.
4. `vw_monthly_revenue_summary` → Rekap bulanan khusus pesanan `status = 'completed'` (baca dari `vw_all_orders`).
5. `vw_order_details` → Detail item pesanan (4 tabel di-JOIN: `order_details`, `orders`, `users`, `alat_musik`) + hitung `subtotal`.
6. `vw_user_sessions` → Daftar sesi login user + status `'Logged In'` / `'Logged Out'` pakai `CASE WHEN`.

---

### 🔐 Sistem Login & Keamanan Autentikasi (Hash `bcrypt` + Stateful JWT + Session DB)

Kalau dosen nanya **"Sistem login kamu pakai JWT token, hash, atau session? Cara kerjanya gimana?"**, jawab tegas:
> **Proyek ini pakai KETIGANYA sekaligus (Hybrid / Stateful JWT):**
> 1. **Password Hashing (`bcrypt`)** → untuk mengamankan **password** di database (tidak pernah simpan password asli!).
> 2. **JWT Token (`HS256` via library `jose`)** → sebagai **kartu akses** bertanda tangan kriptografi di header `Authorization: Bearer <token>`.
> 3. **Database Session (`user_sessions`)** → untuk melacak status sesi aktif di PostgreSQL agar token bisa **langsung dimatikan saat Logout** dan menerapkan aturan **1 akun = 1 sesi aktif**.

#### Ringkasan Perbedaan Peran (Jangan Sampai Ketukar!)
| Mekanisme | Dipakai Untuk | Library / Lokasi Kode | Sifat & Alasan Dipakai |
|---|---|---|---|
| **Hash (`bcrypt`)** | Mengamankan **password** saat Register & Login | `Bun.password.hash` & `Bun.password.verify` (`src/services/auth.service.ts`) | **Satu arah (*one-way*)** + otomatis pakai *salt* acak. Tidak bisa di-decrypt balik. Dua user dengan password sama menghasilkan hash berbeda. |
| **JWT Token (`HS256`)** | **Kartu identitas** di setiap request API | `SignJWT` & `jwtVerify` dari `jose` (`auth.service.ts`, `auth.middleware.ts`) | Payload (`userId`, `email`, `role`) di-encode Base64 (**bukan enkripsi**), tapi dikunci dengan **tanda tangan digital (`JWT_SECRET`)** berlaku **7 hari** + `jti` UUID unik. |
| **Session DB (`user_sessions`)** | Kontrol **sesi aktif & logout instan** | `create_user_session`, `get_active_session_by_token`, `logout_user_session` (`20260819_...sql`) | Membuat JWT jadi **Stateful**: token bisa langsung dicabut saat logout/login ulang, dan role user selalu dicek ulang ke DB. |

#### Alur Lengkap 4 Tahap Autentikasi (Dari Register Sampai Logout)

```text
1. REGISTER (POST /auth/register)
   Password asli ("rahasia123") ──▶ Bun.password.hash (bcrypt, cost: 4) ──▶ Simpan hash ke tabel users (role otomatis 'customer')

2. LOGIN (POST /auth/login)
   Cari email (get_user_with_password_by_email) ──▶ Bun.password.verify(input, hashDB)
   ──▶ Cocok? Buat JWT (HS256 + JWT_SECRET, exp 7d, jti UUID)
   ──▶ CALL create_user_session (pg_advisory_xact_lock + matikan sesi lama + simpan sesi baru)
   ──▶ Kembalikan { user (tanpa password), token } ke client

3. AKSES ENDPOINT TERPROTEKSI (Header: Authorization: Bearer <token>)
   Lapis 1 (Express - jwtVerify)       : Cek tanda tangan JWT_SECRET & masa berlaku (exp)
   Lapis 2 (DB - get_active_session)   : Cek token ada di user_sessions, is_active = TRUE, expires_at > NOW(), & cocokkan userId + role dengan tabel users
   Lapis 3 (RBAC - authorize & DB)     : Cek role ('admin'/'customer') + order_actor(token) cek kecocokan dengan session_user DB (toko_admin / toko_customer)

4. LOGOUT (POST /auth/logout)
   CALL logout_user_session(token) ──▶ UPDATE user_sessions SET is_active = FALSE, logout_at = NOW()
   ──▶ Token lama langsung mati detik itu juga (401 Unauthorized jika dipakai lagi!)
```

#### 5 Poin Keamanan Krusial yang Sering Jadi Nilai Plus di Depan Dosen:
1. **Password tidak pernah disimpan plaintext & tidak pernah bocor di response:** Saat login berhasil, kolom `password` langsung dibuang (`const { password: _, ...publicUser } = user`) sebelum dikirim ke JSON response.
2. **Pesan error login sengaja disamakan (`"Invalid email or password"`):** Baik email tidak terdaftar maupun password salah, responsnya tetap `401` dengan pesan sama agar penyerang tidak bisa menebak email siapa saja yang terdaftar (*prevent user enumeration*).
3. **Kenapa JWT tidak bisa dipalsukan walau payload-nya bisa di-decode Base64?** Karena bagian ke-3 JWT adalah **Signature (`HS256`)** yang dibuat pakai `JWT_SECRET` di server (`.env`). Jika customer iseng mengubah payload `"role": "customer"` menjadi `"role": "admin"` di jwt.io, tanda tangannya langsung tidak cocok saat dicek `jwtVerify()` → ditolak **`401 Unauthorized`**.
4. **Kenapa masih simpan token di `user_sessions` (Stateful JWT)?** Pada JWT biasa (*stateless*), kalau user logout atau token dicuri, token masih tetap hidup sampai 7 hari ke depan! Dengan `user_sessions`, begitu user klik **Logout** atau **Login di perangkat baru**, token lama langsung diubah `is_active = FALSE` sehingga **langsung tidak berlaku**.
5. **Anti *Race Condition* saat Login (`pg_advisory_xact_lock`):** Di prosedur `create_user_session`, PostgreSQL mengunci transaksi per `p_user_id` dulu sebelum menonaktifkan sesi lama dan menyisipkan sesi baru, agar 2 request login bersamaan tidak menciptakan 2 sesi aktif ganda.

---

## 3. Bedah Migration & SQL PostgreSQL (Inti MBD!)

Urutan file migrasi dijalankan dalam **1 transaksi utuh** oleh `src/database/migrate.ts`:
1. `20260817_create_toko_schema.sql` + `seed` → Buat 5 tabel (`users`, `alat_musik`, `orders`, `order_details`, `user_sessions`), ENUM `user_role`, Foreign Key, & B-Tree Index.
2. `20261214_order_history.sql` → Tambah kolom `status` & `cancelled_at`, ubah FK `orders.user_id` jadi `ON DELETE RESTRICT`, buat `UNIQUE INDEX (order_id, alat_id)`.
3. `20260825_create_toko_triggers.sql` → Trigger `created_at`, `updated_at`, dan validasi stok tidak boleh `< 0`.
4. `20260827_create_toko_views.sql` → Buat 6 View.
5. `20260817_create_toko_function.sql` → Function `get_total_revenue_by_month`.
6. `20260817_create_alat_musik_procedure_function.sql` → CRUD + Soft/Hard Delete alat musik.
7. `20260819_create_users_procedure_function.sql` → Register, login session (pakai `pg_advisory_xact_lock`), logout.
8. `20260824_create_orders_procedure_function.sql` → `order_actor`, `list_orders`, `get_order_by_id`, `process_order_checkout`, `process_order_cancel`, `complete_order`.
9. `20260831_create_toko_privileges.sql` → **Terakhir!** Cabut semua akses (`REVOKE ALL`) lalu beri izin seminimal mungkin (`GRANT`).

### A. Konsep JOIN (Relasi Tabel)
- **`INNER JOIN`**: Hanya mengambil baris yang punya pasangan cocok di **kedua tabel**.  
  *Contoh di proyek:* `vw_order_details` menggabungkan `order_details` INNER JOIN `orders` INNER JOIN `users` INNER JOIN `alat_musik`.
- **`LEFT JOIN`**: Mengambil **semua data di tabel kiri**, walaupun tabel kanannya belum punya pasangan (hasil kolom kanan jadi `NULL`).  
  *Contoh di proyek:* `vw_all_orders` pakai `FROM orders ... LEFT JOIN order_details`, supaya header order tetap muncul walau detailnya kosong, lalu `COALESCE(SUM(...), 0)` mengubah `NULL` jadi `0`.
- **`RIGHT JOIN`**: Kebalikan `LEFT JOIN` (semua data tabel kanan tetap diambil).

### B. Beda FUNCTION vs STORED PROCEDURE di PostgreSQL
| Aspek | FUNCTION | STORED PROCEDURE |
|---|---|---|
| **Cara Panggil** | `SELECT * FROM nama_fungsi(...)` | `CALL nama_prosedur(...)` |
| **Nilai Balik** | **Wajib** punya `RETURNS` (nilai tunggal / `TABLE` / `SETOF` / `TRIGGER` / `VOID`) | Tidak wajib return; kalau butuh hasil balik pakai parameter `INOUT` (contoh: `INOUT p_order_id INT`) |
| **Tujuan di Proyek** | Baca data / hitung nilai (contoh: `list_orders`, `get_order_by_id`, `get_total_revenue_by_month`) | Alur bisnis tulis/ubah data yang kompleks (contoh: `process_order_checkout`, `process_order_cancel`, `delete_alat_musik`) |
| **Kontrol Transaksi** | Tidak bisa `COMMIT` / `ROLLBACK` di dalamnya | Bisa kontrol transaksi (catatan: di PostgreSQL, prosedur `SECURITY DEFINER` tidak boleh tulis `COMMIT` manual di dalam body; seluruh `CALL` otomatis berjalan dalam 1 transaksi atomik — kalau ada `RAISE EXCEPTION`, semua perubahan otomatis di-**ROLLBACK**!). |

### C. Trigger Otomatis (`20260825_create_toko_triggers.sql`)
Trigger = fungsi yang **jalan otomatis** saat ada event `INSERT` / `UPDATE` / `DELETE` di tabel.
1. `BEFORE INSERT` pada semua 5 tabel → otomatis isi `NEW.created_at := NOW(); NEW.updated_at := NOW();`.
2. `BEFORE UPDATE` pada semua 5 tabel → otomatis perbarui `NEW.updated_at := NOW();`.
3. `BEFORE UPDATE ON alat_musik` (`validate_stock_change`) → kalau `NEW.stock_quantity < 0`, langsung lempar `RAISE EXCEPTION` sehingga stok **mustahil jadi minus**!

### D. Transaction (`BEGIN`, `COMMIT`, `ROLLBACK`) & Row Locking (`FOR UPDATE`)
Bayangkan customer checkout **2 gitar + 999.999 drum** dalam satu request `CALL process_order_checkout(...)`:
1. Header `orders` di-INSERT.
2. Loop item 1 (gitar): stok gitar dikurangi (`UPDATE alat_musik SET stock_quantity = stock_quantity - item.quantity WHERE id = ... AND is_active AND stock_quantity >= item.quantity`), detail gitar di-INSERT.
3. Loop item 2 (drum): stok kurang → `IF NOT FOUND THEN RAISE EXCEPTION 'Product unavailable or insufficient stock';`.
4. **Efek Atomicity (ROLLBACK otomatis):** Begitu `RAISE EXCEPTION` terjadi, PostgreSQL **membatalkan seluruh transaksi** — header order batal tersimpan, dan **stok gitar yang tadi sempat kepotong otomatis kembali utuh!**
5. Kalau semua item sukses sampai `END;`, transaksi di-**COMMIT** permanen.

**Kenapa pakai `FOR UPDATE` di `process_order_cancel` & `ORDER BY alat_id` di checkout?**
- `SELECT ... FOR UPDATE` **mengunci baris (Row-Level Locking)** agar jika Customer dan Admin menekan tombol Cancel bersamaan di milidetik yang sama, transaksi kedua **harus antre**. Begitu transaksi pertama selesai (status jadi `cancelled`), transaksi kedua melihat status sudah `cancelled` lalu ditolak dengan error `409 Conflict` (`ERRCODE = 'P0409'`). Stok tidak akan pernah balik 2 kali!
- `ORDER BY alat_id` memastikan semua transaksi mengunci baris produk dalam **urutan ID yang sama** untuk mencegah **Deadlock** (saling tunggu selamanya).

### E. User Privilege, `GRANT` / `REVOKE`, & `SECURITY DEFINER` (`20260831_create_toko_privileges.sql`)
Proyek ini punya **4 akun PostgreSQL** (`setup_roles.sql` & `pools.ts`) — tidak pakai 1 akun superuser!
- `toko_user` → Pemilik database, **hanya** untuk menjalankan `bun run migrate`.
- `toko_auth` → Khusus login, register, cek sesi, logout.
- `toko_customer` (anggota `pelanggan_role`) → Hanya untuk request dari customer.
- `toko_admin` (anggota `admin_role`) → Hanya untuk request dari admin.

#### Bedah Arti Tiap Jenis `GRANT` & `REVOKE` (Sering Ditanya Dosen!)

| Perintah di SQL | Fungsinya Buat Apa? | Contoh di Proyek |
|---|---|---|
| `REVOKE ALL ON ALL TABLES / ROUTINES / SEQUENCES` | **Kunci semua pintu dulu** sebelum bagi izin (prinsip *Least Privilege*). Semua role & `PUBLIC` tidak boleh sentuh tabel fisik langsung. | `REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, pelanggan_role, admin_role, toko_auth;` |
| `ALTER DEFAULT PRIVILEGES ... REVOKE` | Mengatur aturan untuk **objek baru di masa depan** supaya tabel/procedure baru yang dibuat `toko_user` tidak otomatis terbuka ke `PUBLIC`. | `ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON ROUTINES FROM PUBLIC;` |
| `GRANT USAGE ON SCHEMA public` | Izin **"boleh masuk ke ruangan/schema `public`"** untuk mencari function/procedure. Tanpa ini, `GRANT EXECUTE` tetap ditolak! | `GRANT USAGE ON SCHEMA public TO pelanggan_role, admin_role, toko_auth;` |
| `GRANT EXECUTE ON FUNCTION` | Izin **menjalankan Function** (dipakai untuk **semua operasi baca**, termasuk yang membungkus View seperti katalog, laporan, sesi, dan order). | `GRANT EXECUTE ON FUNCTION list_active_alat_musik(VARCHAR), get_active_alat_musik_by_id(INT) TO pelanggan_role;` & `GRANT EXECUTE ON FUNCTION list_monthly_revenue_summary(), list_user_sessions() TO admin_role;` |
| `GRANT EXECUTE ON PROCEDURE` | Izin **menjalankan Stored Procedure** (untuk ubah/tulis data seperti checkout, cancel, CRUD alat musik, login/logout). | `GRANT EXECUTE ON PROCEDURE process_order_checkout(VARCHAR, JSONB, INT) TO pelanggan_role;` |

#### Kenapa Sama Sekali TIDAK PAKAI `GRANT SELECT / INSERT / UPDATE / DELETE` (Bahkan ke View Sekalipun)?
Di proyek ini, `20260831_create_toko_privileges.sql` menerapkan **Strict Least Privilege (100% `GRANT EXECUTE`, 0 `GRANT SELECT`)**:
1. **Kenapa tidak boleh `GRANT SELECT ON users`?**  
   Karena tabel `users` berisi kolom **`password` (hash bcrypt)** dan data seluruh pengguna. Kalau `toko_customer` bisa `SELECT * FROM users`, dia bisa mengintip akun semua orang!
2. **Kenapa tidak boleh `GRANT SELECT ON vw_all_orders` ke `pelanggan_role`?**  
   Karena `vw_all_orders` berisi **nota seluruh pelanggan** (Budi, Siti, dll). `GRANT SELECT` tidak bisa membatasi per baris — kalau dikasih izin itu, Budi bisa baca nota Siti! Solusinya: bungkus dengan **`GRANT EXECUTE ON FUNCTION list_orders(token)`** yang memfilter `WHERE actor.role = 'admin' OR o.user_id = actor.id`.
3. **Kenapa View lain (`vw_active_alat_musik`, `vw_monthly_revenue_summary`, `vw_user_sessions`) juga tidak dikasih `GRANT SELECT`, melainkan dibungkus Function `SECURITY DEFINER`?**  
   - **Seragam & mudah diaudit:** Semua pintu masuk database cuma lewat `GRANT EXECUTE` ke Function/Procedure — tidak campur-campur antara `GRANT SELECT` dan `GRANT EXECUTE`.
   - **Kontrol query penuh di sisi DB:** Role aplikasi tidak bisa menembakkan query bebas (`SELECT` sembarangan) langsung ke tabel atau view; hanya operasi dan parameter resmi yang didefinisikan di Function yang diizinkan.
   - **Mudah dikembangkan tanpa ubah hak akses:** Kalau suatu saat perlu tambah filter kepemilikan, masking kolom, atau audit log, cukup ubah isi Function-nya tanpa perlu bongkar `GRANT`/`REVOKE`.
   - **View tetap bermanfaat:** View tetap dipakai sebagai *abstraksi query* internal (`RETURNS SETOF vw_...`) supaya query `JOIN`/`GROUP BY` tetap bersih dan reusable, tapi tidak diekspos langsung ke role aplikasi.
4. **Kenapa tidak boleh `GRANT INSERT / UPDATE / DELETE` ke tabel `orders` atau `alat_musik`?**  
   Kalau `toko_customer` punya izin `UPDATE alat_musik`, dia bisa nakal mengubah harga gitar jadi Rp1 atau mengubah stok sembarangan! Dengan hanya memberi **`GRANT EXECUTE ON PROCEDURE process_order_checkout(...)`**, customer **cuma bisa lewat jalur resmi** yang sudah ada validasi stok, harga resmi dari DB, dan rollback otomatis.

#### Lalu Bagaimana Prosedur Bisa Ubah Tabel Kalau User-nya Tidak Punya Izin Tabel?
👉 Jawabannya: **`SECURITY DEFINER`**!
- Prosedur/fungsi diberi label `SECURITY DEFINER` + `SET search_path = pg_catalog, public, pg_temp`.
- Artinya: saat `toko_customer` memanggil `CALL process_order_checkout(...)`, PostgreSQL menjalankan isi prosedur memakai **hak akses pembuatnya (`toko_user`)**.
- Sebelum menyentuh data, prosedur wajib memanggil `order_actor(p_token)` yang mengecek: token aktif + belum expired + cocok dengan `session_user` (`toko_customer` atau `toko_admin`). Ini mirip konsep **Row-Level Security (RLS)** lewat fungsi: Customer A hanya bisa lihat/batalkan order miliknya sendiri.

> **⚠️ Jebakan Saat Bikin Procedure/Function Baru:**  
> Kalau kamu menambah procedure baru saat live coding, **wajib tambahkan `GRANT EXECUTE`-nya di `20260831_create_toko_privileges.sql`** (bagian paling akhir migrasi) lalu jalankan `bun run migrate`. Kalau lupa, Express akan melempar error `permission denied for procedure ...`!

---

## 4. Kamus Istilah & Syntax Penting (+ Contoh Kode)

Biar kalau dosen menunjuk satu kata di layar dan nanya *"Ini artinya apa?"*, kamu langsung bisa jawab!

### A. Kelompok Perintah SQL
| Istilah | Kepanjangan / Arti | Contoh di Proyek |
|---|---|---|
| **DDL** | *Data Definition Language* — urus **struktur** tabel/index | `CREATE TABLE`, `ALTER TABLE`, `CREATE INDEX`, `CREATE TYPE` |
| **DML** | *Data Manipulation Language* — ubah **isi** data | `INSERT INTO`, `UPDATE ... SET`, `DELETE FROM` |
| **DQL** | *Data Query Language* — **baca** data | `SELECT ... FROM ... WHERE ...` |
| **DCL** | *Data Control Language* — atur **hak akses** | `GRANT`, `REVOKE`, `ALTER DEFAULT PRIVILEGES` |
| **TCL** | *Transaction Control Language* — atur **transaksi** | `BEGIN`, `COMMIT`, `ROLLBACK` |

### B. Klausa & Keyword PL/pgSQL yang Ada di File Migrasi Kita
| Keyword / Istilah | Arti Singkat | Contoh Kode di Proyek |
|---|---|---|
| `DECLARE ... BEGIN ... END;` | `DECLARE` siapkan variabel lokal; `BEGIN ... END` pagar blok kode PL/pgSQL. | `DECLARE actor RECORD; BEGIN ... END;` |
| `COALESCE(a, b)` | Ambil nilai pertama yang **tidak NULL**. Cocok buat partial update atau ganti `NULL` jadi `0`. | `SET price = COALESCE(p_price, price)` (kalau `p_price` kosong, pakai harga lama!) |
| `RETURNING ... INTO` | Langsung ambil nilai kolom (biasanya `id` atau `price`) dari baris yang baru di-INSERT/UPDATE. | `INSERT INTO orders (user_id) VALUES (actor.id) RETURNING id INTO p_order_id;` |
| `INOUT` | Parameter Stored Procedure yang bisa menerima input sekaligus mengembalikan nilai keluar. | `CREATE PROCEDURE create_alat_musik(..., INOUT p_alat_id INT)` → dipanggil pakai `NULL` di akhir. |
| `IF NOT FOUND` | Mengecek apakah query `SELECT`/`UPDATE`/`DELETE` tepat di atasnya **tidak menemukan/mengubah 1 baris pun**. | `IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;` |
| `RAISE EXCEPTION` | Melempar error dari SQL dan otomatis membatalkan (ROLLBACK) transaksi. Bisa kasih `ERRCODE`. | `RAISE EXCEPTION 'Order already cancelled' USING ERRCODE = 'P0409';` |
| `PERFORM` | Memanggil function di dalam PL/pgSQL tanpa menyimpan hasilnya ke variabel (pengganti `SELECT`). | `PERFORM pg_advisory_xact_lock(p_user_id);` |
| `jsonb_to_recordset` | Membongkar array JSONB dari body Postman menjadi baris-baris tabel sementara agar bisa di-loop & di-`GROUP BY`. | `FROM jsonb_to_recordset(p_items) AS i(alat_id INT, quantity INT)` |
| `BOOL_AND(...)` | Memastikan **semua** baris dalam satu grup memenuhi syarat `TRUE` (biar input `6` dan `-1` tetap ditolak walau jumlahnya `5`). | `BOOL_AND(COALESCE(quantity > 0, FALSE)) AS valid` |
| `FOR UPDATE` | Mengunci baris yang dipilih sampai transaksi selesai (`COMMIT`/`ROLLBACK`) untuk cegah *race condition*. | `SELECT status INTO current_status FROM orders WHERE id = p_order_id FOR UPDATE;` |
| `SECURITY DEFINER` | Menjalankan fungsi/prosedur dengan hak milik **pembuatnya**, bukan pemanggilnya. | `LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp` |
| `ON DELETE RESTRICT` | Menolak penghapusan data induk jika masih dipakai di tabel anak (dipakai di `orders.user_id` agar akun yang punya nota tidak bisa dihapus). | `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE RESTRICT` |
| `ON DELETE CASCADE` | Jika data induk dihapus, data anak ikut terhapus otomatis (dipakai di `user_sessions.user_id`). | `FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE` |
| **Soft Delete vs Hard Delete** | **Soft Delete**: data tidak dihapus fisik, cuma `UPDATE is_active = FALSE` agar riwayat nota aman. **Hard Delete**: `DELETE FROM` permanen. | Lihat `delete_alat_musik`: cek `order_details` dulu; kalau pernah dibeli → Soft Delete, kalau belum → Hard Delete. |

### C. Istilah Express.js / REST API & HTTP Status Code
| Istilah / Kode | Arti Singkat | Contoh |
|---|---|---|
| `req.params` | Data yang diambil dari **path URL** (`:id`) | `GET /orders/42` → `req.params.id` = `"42"` |
| `req.query` | Data filter setelah tanda tanya `?` di URL | `GET /alat-musik?category=Gitar` → `req.query.category` = `"Gitar"` |
| `req.body` | Data JSON yang dikirim di tab **Body → raw → JSON** | `{ "items": [{ "alat_id": 1, "quantity": 2 }] }` |
| **Bun** | Runtime JS/TS + Package Manager (pengganti Node.js & npm) dengan driver PostgreSQL (`SQL`) & `bcrypt` (`Bun.password`) bawaan | `bun dev`, `bun run migrate`, `import { SQL } from "bun"` |
| **JWT** | *JSON Web Token* — kartu tanda pengenal login bertanda tangan kriptografi | Header `Authorization: Bearer eyJhbGci...` |
| **RBAC** | *Role-Based Access Control* — batasi endpoint berdasarkan role | `authorize("admin")` atau `authorize("customer")` |
| **Zod** | Library validasi bentuk & tipe data sebelum masuk ke database | `createOrderSchema.safeParse(req.body)` |
| `200 OK` / `201 Created` | Sukses (`201` khusus kalau berhasil bikin data baru via `POST`) | Checkout berhasil → `201`, Lihat/Edit/Hapus berhasil → `200` |
| `400 Bad Request` | Input salah / validasi Zod gagal / stok tidak cukup | Kirim `quantity: -5` atau ID berupa huruf `"abc"` |
| `401 Unauthorized` | Belum login, token salah, expired, atau sudah logout | Panggil `GET /orders` tanpa Bearer Token |
| `403 Forbidden` | Sudah login, tapi **role-nya tidak boleh** akses endpoint ini | Customer mencoba akses `GET /reports/revenue` atau `DELETE /alat-musik/1` |
| `404 Not Found` | Data tidak ada, atau customer mencoba intip order milik orang lain | Budi buka `GET /orders/3` milik Siti → `404` |
| `409 Conflict` | Bentrok aturan bisnis / data sudah dipakai | Cancel order yang sudah `cancelled`, atau hapus akun yang masih punya nota |
| `500 Internal Server Error` | Bug/error tak terduga di server atau koneksi DB mati | Cek log terminal Bun! |

---

## 5. Resep Cepat Live Coding / Case Dadakan dari Dosen

Kalau saat presentasi atau ujian praktikum dosen bilang: **"Coba tambahin fitur DELETE ini / GET ini / POST ini / PATCH ini!"**, jangan panik! Selalu ikuti **Pola 5 Lapisan** ini:

```text
1. SQL (Procedure/View + GRANT) ──▶ 2. Model (Zod) ──▶ 3. Repository (Query/CALL) ──▶ 4. Service ──▶ 5. Controller ──▶ 6. Route
```

Berikut **5 Resep Siap Pakai** yang paling sering diminta dosen:

---

### 🔥 Case 1A: `DELETE` Alat Musik (Sudah Ada di Proyek — Soft vs Hard Delete)
*Alur: Admin kirim `DELETE /api/v1/alat-musik/42` → cek apakah pernah ada di `order_details` → kalau pernah: `UPDATE is_active = FALSE`, kalau belum: `DELETE FROM alat_musik`.*

```sql
-- 1. SQL (src/database/migrations/20260817_create_alat_musik_procedure_function.sql)
CREATE OR REPLACE PROCEDURE delete_alat_musik(p_id INT, INOUT p_result VARCHAR)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM alat_musik WHERE id = p_id) THEN
        RAISE EXCEPTION 'Alat musik with ID % not found', p_id;
    END IF;

    IF EXISTS (SELECT 1 FROM order_details WHERE alat_id = p_id) THEN
        UPDATE alat_musik SET is_active = FALSE WHERE id = p_id;
        p_result := 'Alat musik dinonaktifkan (soft delete)';
    ELSE
        DELETE FROM alat_musik WHERE id = p_id;
        p_result := 'Alat musik dihapus permanen (hard delete)';
    END IF;
END;
$$;
```
```ts
// 2. Repository (src/repositories/alat-musik.repository.ts)
const [result] = await adminSql<{ p_result: string }[]>`CALL delete_alat_musik(${id}, NULL)`;

// 3. Controller (src/controllers/alat-musik.controller.ts)
export const destroy = asyncHandler(async (req, res) => {
  const result = alatMusikIdParamSchema.safeParse(req.params);
  if (!result.success) throw new ValidationError("Invalid alat musik ID");
  const message = await deleteAlatMusik(result.data.id);
  res.json({ success: true, message });
});

// 4. Route (src/routes/alat-musik.route.ts)
router.delete("/:id", authenticate, authorize("admin"), destroy);
```

---

### 🔥 Case 1B: Kalau Dosen Minta Buat `DELETE` Baru — Misal "Hapus Akun Sendiri" (`DELETE /api/v1/auth/account`)
*Aturan: Identitas diambil dari token (bukan URL!). Kalau akun masih punya nota, otomatis ditolak `409 Conflict` karena `ON DELETE RESTRICT`. Kalau belum punya nota, akun & `user_sessions`-nya (CASCADE) langsung terhapus.*

```sql
-- 1. SQL Procedure + GRANT (taruh GRANT di 20260831_create_toko_privileges.sql!)
CREATE OR REPLACE PROCEDURE delete_own_account(p_token VARCHAR)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE actor RECORD;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    DELETE FROM users WHERE id = actor.id;
    IF NOT FOUND THEN RAISE EXCEPTION 'Account not found'; END IF;
END;
$$;

GRANT EXECUTE ON PROCEDURE delete_own_account(VARCHAR) TO pelanggan_role, admin_role;
```
```ts
// 2. Repository (src/repositories/auth.repository.ts)
export async function deleteOwnAccount(token: string, role: string) {
  const sql = role === "admin" ? adminSql : customerSql;
  await sql`CALL delete_own_account(${token})`;
}

// 3. Service (src/services/auth.service.ts)
export async function removeOwnAccount(token: string, role: string) {
  await AuthRepository.deleteOwnAccount(token, role);
}

// 4. Controller (src/controllers/auth.controller.ts)
export const deleteAccount = asyncHandler(async (req, res) => {
  const user = getAuthUser(req);
  await removeOwnAccount(req.token!, user.role);
  res.status(200).json({ success: true, message: "Account deleted" });
});

// 5. Route (src/routes/auth.route.ts)
router.delete("/account", authenticate, deleteAccount);
```

---

### 🔥 Case 2: Buat `GET` Filter Baru — Misal "Cari Produk Stok Rendah" (`GET /api/v1/alat-musik/stok-rendah?batas=5`)
*Karena semua akses baca memakai Function `SECURITY DEFINER` (0 `GRANT SELECT`), buat function baru yang membaca dari `vw_active_alat_musik` lalu beri `GRANT EXECUTE` ke `pelanggan_role`.*

```sql
-- 1. SQL Function + GRANT (taruh GRANT di 20260831_create_toko_privileges.sql!)
CREATE OR REPLACE FUNCTION list_low_stock_alat_musik(p_limit INT)
RETURNS SETOF vw_active_alat_musik
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT *
    FROM vw_active_alat_musik
    WHERE stock_quantity <= p_limit
    ORDER BY stock_quantity ASC, alat_id ASC;
$$;

GRANT EXECUTE ON FUNCTION list_low_stock_alat_musik(INT) TO pelanggan_role;
```

```ts
// 2. Repository (src/repositories/alat-musik.repository.ts)
export async function findLowStock(limit: number) {
  return customerSql`SELECT * FROM list_low_stock_alat_musik(${limit})`;
}

// 3. Controller (src/controllers/alat-musik.controller.ts)
export const lowStock = asyncHandler(async (req, res) => {
  const result = z.coerce.number().int().min(0).max(2147483647).safeParse(req.query.batas ?? 5);
  if (!result.success) throw new ValidationError("Batas stok tidak valid");
  const data = await findLowStock(result.data);
  res.json({ success: true, data });
});

// 4. Route (src/routes/alat-musik.route.ts)
// ⚠️ PENTING: Daftarkan SEBELUM router.get("/:id", show)! Kalau terbalik, "stok-rendah" dianggap sebagai :id!
router.get("/stok-rendah", lowStock);
router.get("/:id", show);
```

---

### 🔥 Case 3: Buat `POST` Transaksi Baru — Misal "Admin Restock Barang" (`POST /api/v1/alat-musik/:id/restock`)
*Aturan: Hanya admin. Penambahan stok harus atomik (`stock_quantity = stock_quantity + p_quantity`) supaya kalau 2 admin restock barengan, stok tidak saling menimpa.*

```sql
-- 1. SQL Procedure + GRANT
CREATE OR REPLACE PROCEDURE restock_product(p_token VARCHAR, p_id INT, p_quantity INT)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE actor RECORD;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    IF actor.role <> 'admin' THEN RAISE EXCEPTION 'Admin required'; END IF;
    IF p_quantity IS NULL OR p_quantity <= 0 THEN RAISE EXCEPTION 'Quantity must be positive'; END IF;

    UPDATE alat_musik SET stock_quantity = stock_quantity + p_quantity
    WHERE id = p_id AND is_active;

    IF NOT FOUND THEN RAISE EXCEPTION 'Product not found'; END IF;
END;
$$;

GRANT EXECUTE ON PROCEDURE restock_product(VARCHAR, INT, INT) TO admin_role;
```
```ts
// 2. Repository (src/repositories/alat-musik.repository.ts)
export async function restockProduct(token: string, id: number, quantity: number) {
  await adminSql`CALL restock_product(${token}, ${id}, ${quantity})`;
}

// 3. Controller (src/controllers/alat-musik.controller.ts)
export const restock = asyncHandler(async (req, res) => {
  const id = alatMusikIdParamSchema.safeParse(req.params);
  const body = z.object({ quantity: z.number().int().min(1) }).safeParse(req.body);
  if (!id.success || !body.success) throw new ValidationError("Data stok tidak valid");
  await restockProduct(req.token!, id.data.id, body.data.quantity);
  res.json({ success: true, message: "Stok ditambahkan" });
});

// 4. Route (src/routes/alat-musik.route.ts)
router.post("/:id/restock", authenticate, authorize("admin"), restock);
```

---

### 🔥 Case 4: Buat `PATCH` Update Baru — Misal "Ganti Nama Profil Sendiri" (`PATCH /api/v1/auth/profile`)
*⚠️ Jebakan Keamanan: Jangan pernah terima field `role` dari `req.body` (pakai `.strict()` di Zod) agar customer tidak bisa mengangkat dirinya jadi `admin`!*

```sql
-- 1. SQL Procedure + GRANT
CREATE OR REPLACE PROCEDURE update_own_name(p_token VARCHAR, p_name VARCHAR)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, public, pg_temp AS $$
DECLARE actor RECORD;
BEGIN
    SELECT * INTO actor FROM order_actor(p_token);
    IF p_name IS NULL OR LENGTH(TRIM(p_name)) = 0 OR LENGTH(TRIM(p_name)) > 150 THEN
        RAISE EXCEPTION 'Name must contain 1 to 150 characters';
    END IF;
    UPDATE users SET name = TRIM(p_name) WHERE id = actor.id;
END;
$$;

GRANT EXECUTE ON PROCEDURE update_own_name(VARCHAR, VARCHAR) TO pelanggan_role, admin_role;
```
```ts
// 2. Repository (src/repositories/auth.repository.ts)
export async function updateOwnName(token: string, role: string, name: string) {
  const sql = role === "admin" ? adminSql : customerSql;
  await sql`CALL update_own_name(${token}, ${name})`;
}

// 3. Controller (src/controllers/auth.controller.ts)
export const updateProfile = asyncHandler(async (req, res) => {
  const result = z.object({ name: z.string().trim().min(1).max(150) }).strict().safeParse(req.body);
  if (!result.success) throw new ValidationError("Invalid profile data");
  await changeOwnName(req.token!, getAuthUser(req).role, result.data.name);
  res.json({ success: true, message: "Name updated" });
});

// 4. Route (src/routes/auth.route.ts)
router.patch("/profile", authenticate, updateProfile);
```

---

### 🔥 Case 5: Demo Manual `BEGIN / COMMIT / ROLLBACK` di PostgreSQL
Kalau dosen suruh tunjukkan transaksi manual di psql / SQLTools (lihat juga `src/database/transaksi_commit_rollback.sql`):
```sql
-- 1. Cek stok awal
SELECT id, name, stock_quantity FROM alat_musik WHERE id = 1;

-- 2. Demo ROLLBACK (perubahan dibatalkan, stok kembali semula)
BEGIN;
UPDATE alat_musik SET stock_quantity = stock_quantity + 3 WHERE id = 1;
SELECT stock_quantity FROM alat_musik WHERE id = 1; -- terlihat bertambah 3
ROLLBACK;

SELECT stock_quantity FROM alat_musik WHERE id = 1; -- balik ke angka awal!

-- 3. Demo COMMIT (perubahan disimpan permanen)
BEGIN;
UPDATE alat_musik SET stock_quantity = stock_quantity + 3 WHERE id = 1;
COMMIT;
```

---

## 6. Tata Cara Pakai Postman, Ekstensi PostgreSQL, & Skenario Demo

### A. Tata Cara Pakai di Postman (Dari Nol Sampai Jalan)
1. **Nyalakan server dulu di terminal VS Code:**
   ```powershell
   bun dev
   ```
   Pastikan muncul pesan server jalan di port `3000` (`http://localhost:3000`).
2. **Import 2 file JSON ke Postman:**
   - Klik tombol **Import** (pojok kiri atas Postman).
   - Pilih **file `.json`-nya langsung** dari folder `toko-alat-musik-api/` (jangan upload foldernya):
     1. `toko-alat-musik-api.postman_collection.json` (berisi 27 request siap pakai).
     2. `toko-alat-musik-local.postman_environment.json` (berisi variabel `baseUrl`, `token`, `adminToken`, `customerToken`, `createdAlatId`, `createdOrderId`).
3. **Pilih Environment (WAJIB!):**
   - Di pojok kanan atas Postman, ubah dropdown dari *No Environment* menjadi **`toko-alat-musik Local`**.
   - Kalau lupa pilih ini, `{{baseUrl}}` dan `{{token}}` tidak terbaca!
4. **Login dulu untuk dapat Token otomatis:**
   - Buka folder **`Auth` → `Login Admin`** → klik **Send** → `adminToken` otomatis tersimpan.
   - Buka folder **`Auth` → `Login Customer`** → klik **Send** → `customerToken` otomatis tersimpan.
   - *(Akun default seed: Admin `admin@tokomusik.com` / `admin123`, Customer `budi@tokomusik.com` / `rahasia123`).*
5. **Cara kirim request manual di Postman (kalau disuruh dosen bikin request baru):**
   - **Pilih HTTP Method** (`GET`, `POST`, `PUT`, `PATCH`, `DELETE`) & ketik URL: `{{baseUrl}}/alat-musik` atau `http://localhost:3000/api/v1/orders`.
   - **Kalau butuh login:** buka tab **Authorization** → Type: **Bearer Token** → isi `{{customerToken}}` atau `{{adminToken}}`.
   - **Kalau butuh kirim JSON (`POST`/`PUT`/`PATCH`):** buka tab **Body** → pilih **raw** → ganti dropdown teks di kanan jadi **JSON** → ketik JSON-nya → klik **Send**.

---

### B. Tata Cara Pakai di Ekstensi PostgreSQL / SQLTools (VS Code)
Dipakai saat dosen minta **cek isi tabel/view langsung di database** atau **demo manual `BEGIN / COMMIT / ROLLBACK`**.

1. **Buat Koneksi Baru:**
   - Buka ikon **SQLTools** (atau **PostgreSQL**) di sidebar kiri VS Code → klik **Add New Connection** (`+`).
   - Pilih driver **PostgreSQL**, lalu isi persis seperti ini:

| Kolom | Isi untuk Pemilik DB (Cek Tabel & Demo Transaksi) |
|---|---|
| **Connection Name** | `Toko Alat Musik (Owner)` |
| **Server / Host** | `localhost` |
| **Port** | `5432` |
| **Database** | `toko_alat_musik` |
| **Username** | `toko_user` |
| **Password** | `Tokomusik1234` |

   - Klik **Test Connection** → kalau hijau/sukses, klik **Save Connection** lalu **Connect**.
   - *(Tips: untuk uji `GRANT` / `REVOKE` saat presentasi, kamu juga bisa bikin koneksi kedua dengan Username `toko_customer`, lalu coba jalankan `SELECT * FROM users;` → pasti muncul `permission denied for table users` sebagai bukti Least Privilege berjalan!)*

2. **Cara Menjalankan Query SQL di VS Code:**
   - Buka file **`src/database/show_tables.sql`** (untuk cek isi semua tabel & view secara aman tanpa menampilkan password/token) atau **`src/database/transaksi_commit_rollback.sql`** (untuk demo transaksi).
   - **Blok (highlight)** query yang mau dijalankan → klik kanan → **Run Selected Query** (atau klik tombol **Run on active connection** / shortcut `Ctrl+E` lalu `Ctrl+E` di SQLTools).
   - Hasil tabel akan langsung muncul di panel sebelah kanan VS Code.

---

### C. Alur Lengkap, Fungsi, Cara Pakai, & Contoh Isian Body di Postman
Biar nggak bingung harus isi apa di tiap endpoint, ikuti panduan berurutan per modul ini:

#### 1. Alur Auth (Daftar → Login → Cek Profil → Sesi → Logout)
| Urutan | Method & URL | Fungsi | Authorization | Contoh Isian Body (`raw` → `JSON`) | Hasil |
|---|---|---|---|---|---|
| 1 | `POST {{baseUrl}}/auth/register` | Daftar akun baru (role otomatis `customer`) | Tidak perlu | `{"name":"Andi","email":"andi@mail.com","password":"rahasia123","confirmPassword":"rahasia123"}` | `201 Created` |
| 2 | `POST {{baseUrl}}/auth/login` | Login & dapat JWT Token (simpan ke env otomatis) | Tidak perlu | Admin: `{"email":"admin@tokomusik.com","password":"admin123"}` — Customer: `{"email":"budi@tokomusik.com","password":"rahasia123"}` | `200 OK` (dapat `data.token`) |
| 3 | `GET {{baseUrl}}/auth/profile` | Cek profil user yang sedang login | Bearer `{{token}}` | *(Kosong — tidak perlu body)* | `200 OK` |
| 4 | `GET {{baseUrl}}/auth/sessions` | Audit daftar sesi login semua user (**Admin only**) | Bearer `{{adminToken}}` | *(Kosong — tidak perlu body)* | `200 OK` |
| 5 | `POST {{baseUrl}}/auth/logout` | Keluar & matikan token di tabel `user_sessions` | Bearer `{{token}}` | *(Kosong — tidak perlu body)* | `200 OK` |

#### 2. Alur Katalog Alat Musik (Lihat → Tambah → Edit → Hapus/Restore)
| Urutan | Method & URL | Fungsi | Authorization | Contoh Isian Body (`raw` → `JSON`) | Hasil |
|---|---|---|---|---|---|
| 1 | `GET {{baseUrl}}/alat-musik` | Lihat semua alat musik aktif (bisa tambah `?category=Gitar`) | Tidak perlu | *(Kosong)* | `200 OK` (ambil `alat_id` dari sini!) |
| 2 | `GET {{baseUrl}}/alat-musik/1` | Lihat detail 1 alat musik (ganti `1` dengan `alat_id`) | Tidak perlu | *(Kosong)* | `200 OK` |
| 3 | `POST {{baseUrl}}/alat-musik` | Tambah alat musik baru (**Admin only**) | Bearer `{{adminToken}}` | `{"name":"Gitar Demo","category":"Gitar","brand":"Yamaha","price":1500000,"stock_quantity":10}` | `201 Created` (dapat `data.alat_id`) |
| 4 | `PUT {{baseUrl}}/alat-musik/{{createdAlatId}}` | Edit sebagian/semua field (**Admin only**). Untuk restore soft-delete kirim `{"is_active":true}` | Bearer `{{adminToken}}` | `{"price":1600000,"stock_quantity":12}` | `200 OK` |
| 5 | `DELETE {{baseUrl}}/alat-musik/{{createdAlatId}}` | Hapus alat musik (**Admin only**): belum pernah dipesan → **Hard Delete**, sudah ada di nota → **Soft Delete** | Bearer `{{adminToken}}` | *(Kosong)* | `200 OK` |

#### 3. Alur Transaksi Pesanan & Laporan (Checkout → Cek Nota → Selesaikan → Laporan → Batalkan)
| Urutan | Method & URL | Fungsi | Authorization | Contoh Isian Body (`raw` → `JSON`) | Hasil |
|---|---|---|---|---|---|
| 1 | `POST {{baseUrl}}/orders` | **Checkout** (**Customer only**). Potong stok atomik, status awal `pending` | Bearer `{{customerToken}}` | `{"items":[{"alat_id":1,"quantity":2},{"alat_id":1,"quantity":3}]}` | `201 Created` (dapat `data.order_id`) |
| 2 | `GET {{baseUrl}}/orders` | Lihat daftar pesanan (Customer: milik sendiri; Admin: semua) | Bearer `{{customerToken}}` / `{{adminToken}}` | *(Kosong)* | `200 OK` |
| 3 | `GET {{baseUrl}}/orders/{{createdOrderId}}` | Lihat rincian nota & subtotal item | Bearer `{{customerToken}}` / `{{adminToken}}` | *(Kosong)* | `200 OK` |
| 4 | `PATCH {{baseUrl}}/orders/{{createdOrderId}}/complete` | Tandai pesanan `pending` jadi `completed` (**Admin only**) agar masuk laporan | Bearer `{{adminToken}}` | *(Kosong)* | `200 OK` |
| 5 | `GET {{baseUrl}}/reports/revenue` | Lihat laporan pendapatan bulanan (**Admin only**) | Bearer `{{adminToken}}` | *(Kosong)* | `200 OK` |
| 6 | `DELETE {{baseUrl}}/orders/{{createdOrderId}}` | **Cancel pesanan** (Pemilik nota / Admin). Status jadi `cancelled` & stok kembali | Bearer `{{customerToken}}` / `{{adminToken}}` | *(Kosong)* | `200 OK` (klik ke-2 → `409 Conflict`) |

> **Tips Cepat Saat Demo:**
> - **Checkout gagal (Demo Rollback):** Kirim body `{"items":[{"alat_id":1,"quantity":2},{"alat_id":2,"quantity":999999}]}` ke `POST {{baseUrl}}/orders` → hasil `400 Bad Request` dan stok `alat_id: 1` **tetap utuh**.
> - **Uji RBAC (Hak Akses):** Panggil `GET {{baseUrl}}/reports/revenue` atau `POST {{baseUrl}}/alat-musik` pakai Bearer `{{customerToken}}` → otomatis ditolak `403 Forbidden`.

---

### D. Urutan Demo Postman Biar Mulus (6 Langkah Sakti)
Impor collection & environment dari folder `toko-alat-musik-api/`, jalankan `bun dev`, lalu ikuti urutan ini:
1. **Login Admin & Login Customer** → Tunjukkan keduanya dapat JWT Token.
2. **Cek Katalog (`GET /api/v1/alat-musik`)** → Catat stok awal produk ID `1` (misal: `15`).
3. **Checkout Customer (`POST /api/v1/orders`)** → Kirim `{ "items": [{ "alat_id": 1, "quantity": 2 }, { "alat_id": 1, "quantity": 3 }] }`. Tunjukkan hasilnya `201 Created`, status `pending`, stok jadi `10`, dan di `GET /api/v1/orders/<id>` **cuma ada 1 baris detail berisi 5 unit** (digabung otomatis oleh `GROUP BY`).
4. **Demo Rollback (`POST /api/v1/orders`)** → Pesan produk 1 sebanyak `2` dan produk 2 sebanyak `999999`. Hasilnya `400 Bad Request`, cek katalog lagi: **stok produk 1 tidak berkurang sama sekali!**
5. **Admin Selesaikan Order (`PATCH /api/v1/orders/<id>/complete`)** → Status jadi `completed`, lalu buka `GET /api/v1/reports/revenue` untuk membuktikan omzet baru masuk laporan setelah `completed`.
6. **Cancel Order (`DELETE /api/v1/orders/<id>`)** → Status jadi `cancelled`, stok balik lagi ke `15`, nota tetap bisa dibaca. Klik `DELETE` sekali lagi → ditolak `409 Conflict` dan stok tetap `15` (tidak balik 2x!).

### Tips Drilling Latihan Bareng AI (15–30 Menit Sebelum Maju)
- **Drilling Simulasi Dosen:** Kirim prompt ke AI: *"Berperanlah sebagai dosen penguji MBD (Pak Bowo) untuk proyek Toko Alat Musik ini. Tanya aku 10 pertanyaan satu per satu seputar alur Postman, Express.js, View, Stored Procedure, Transaction, dan Privilege. Koreksi jawabanku kalau kurang tepat."*
- **Bedah File SQL:** Buka satu file migrasi (misal `20260824_create_orders_procedure_function.sql`), baca dari atas ke bawah, dan pastikan kamu bisa menjelaskan tiap blok `IF`, `FOR item IN`, `UPDATE`, `INSERT`, dan `FOR UPDATE`.

---

## 7. 19 FAQ — Pertanyaan Favorit Dosen (Pak Bowo) & Cara Jawabnya

**Q1: "Coba jelaskan alur aplikasi kamu dari awal sampai akhir."**  
**A:** "Pengunjung bisa melihat katalog lewat `GET /api/v1/alat-musik` lalu daftar (`POST /auth/register`) dan login (`POST /auth/login`) untuk dapat JWT Token. Sebagai customer, dia checkout lewat `POST /api/v1/orders` — stok langsung dipotong dan status jadi `pending`. Admin kemudian menyelesaikan pesanan lewat `PATCH /api/v1/orders/:id/complete` agar masuk ke laporan pendapatan bulanan (`GET /api/v1/reports/revenue`). Jika dibatalkan lewat `DELETE /api/v1/orders/:id`, status berubah jadi `cancelled` dan stok otomatis dikembalikan."

**Q2: "Dapat data `alat_id` dan `order_id` di Postman ini dari mana?"**  
**A:** "`alat_id` didapat dari response JSON `GET /api/v1/alat-musik` sebelumnya, Pak. Sedangkan `order_id` didapat dari response body `data.order_id` hasil `POST /api/v1/orders` yang baru kita eksekusi. Untuk `user_id`, tidak dikirim di body tapi dibaca otomatis dari JWT token di header `Authorization`."

**Q3: "Kenapa saat checkout customer tidak mengirim harga (`price`) di body JSON?"**  
**A:** "Untuk keamanan, Pak. Kalau harga dikirim dari client, user bisa memanipulasi harga jadi Rp1. Jadi prosedur `process_order_checkout` mengambil harga resmi langsung dari tabel `alat_musik` saat memotong stok (`RETURNING price INTO unit_price`), lalu menyalinnya ke `order_details.price` agar riwayat nota lama tidak berubah meski besok harga katalog naik."

**Q4: "Kalau di keranjang customer kirim 2 gitar dan 3 gitar (ID produk sama), kenapa di nota cuma jadi 1 baris berisi 5?"**  
**A:** "Di `process_order_checkout`, array JSONB dibongkar pakai `jsonb_to_recordset` lalu digabung dengan `GROUP BY alat_id` dan `SUM(quantity)`. Selain itu ada `UNIQUE INDEX (order_id, alat_id)` di `order_details` agar tidak ada produk ganda dalam satu nota."

**Q5: "Ini controller-nya ngapain? Kenapa dipisah sama service dan repository?"**  
**A:** "Controller tugasnya terima request (`req.body`, `req.params`, `req.query`), validasi bentuk data pakai Zod, lalu kirim response HTTP + status code. Service mengatur logika bisnis aplikasi (seperti lempar `404 NotFoundError`). Repository khusus menjalankan query SQL ke PostgreSQL. Dipisah biar rapi, mudah dites, dan tidak campur aduk."

**Q6: "Model di Express ini isinya apa?"**  
**A:** "Di proyek ini, folder `src/models/` berisi cetakan struktur data TypeScript (DTO/interface) dan schema validasi **Zod** (misal `createOrderSchema`, `createAlatMusikSchema`) untuk memastikan data yang masuk dan keluar sesuai tipe dan aturan sebelum menyentuh database."

**Q7: "Bedanya `INNER JOIN` dan `LEFT JOIN`? Di mana kamu pakai?"**  
**A:** "`INNER JOIN` hanya mengambil data yang punya pasangan di kedua tabel, contohnya di `vw_order_details` (`order_details` JOIN `orders`, `users`, `alat_musik`). `LEFT JOIN` mengambil semua baris tabel kiri walau tabel kanannya kosong, contohnya di `vw_all_orders` (`orders` LEFT JOIN `order_details`) supaya header order tetap tampil dan `COALESCE` mengubah `NULL` jadi `0`."

**Q8: "Kenapa pakai VIEW? Apa bedanya sama tabel biasa?"**  
**A:** "View adalah tabel virtual hasil query tersimpan, tidak menyimpan data fisik terpisah. Keuntungannya: query `JOIN` dan agregasi (`SUM`, `AVG`, `COUNT`) yang rumit cukup ditulis sekali di database, kode Express jadi simpel (`SELECT * FROM vw_...`), dan kita bisa menyembunyikan kolom sensitif seperti `password` atau produk yang sudah dinonaktifkan."

**Q9: "Bedanya FUNCTION dan STORED PROCEDURE?"**  
**A:** "Function wajib mengembalikan nilai (`RETURNS`), dipanggil pakai `SELECT`, dan di proyek ini dipakai untuk membaca data atau menghitung (misal `list_orders`, `get_total_revenue_by_month`). Stored Procedure tidak wajib return (bisa pakai parameter `INOUT`), dipanggil pakai `CALL`, dan dipakai untuk operasi bisnis yang mengubah banyak tabel sekaligus (misal `process_order_checkout`, `process_order_cancel`)."

**Q10: "Jelaskan alur Transaction (`COMMIT` dan `ROLLBACK`) di proyek kamu!"**  
**A:** "Transaction menjamin prinsip *all-or-nothing* (Atomicity). Contohnya saat `CALL process_order_checkout`: prosedur insert header `orders`, potong stok di `alat_musik`, dan insert `order_details`. Jika item kedua stoknya kurang, `RAISE EXCEPTION` dipicu sehingga PostgreSQL otomatis melakukan **ROLLBACK** — header order batal dibuat dan stok item pertama kembali utuh. Kalau semua berhasil, baru di-**COMMIT** permanen."

**Q11: "Kenapa `DELETE /api/v1/orders/:id` tidak menghapus baris pakai `DELETE FROM orders`?"**  
**A:** "Karena nota pesanan adalah riwayat transaksi bisnis yang harus tetap tercatat untuk audit. Jadi HTTP `DELETE` di sini diterjemahkan oleh prosedur `process_order_cancel` menjadi `UPDATE orders SET status = 'cancelled', cancelled_at = NOW()` sekaligus mengembalikan stok barang."

**Q12: "Kenapa saat admin menghapus alat musik (`DELETE /alat-musik/:id`) hasilnya bisa Soft Delete atau Hard Delete?"**  
**A:** "Di `delete_alat_musik`, prosedur mengecek apakah `alat_id` pernah dipakai di `order_details`. Jika pernah, dilakukan **Soft Delete** (`UPDATE is_active = FALSE`) supaya nota lama tidak rusak/error Foreign Key. Jika belum pernah dibeli sama sekali, aman dilakukan **Hard Delete** (`DELETE FROM alat_musik`)."

**Q13: "Trigger di proyek kamu dipakai buat apa saja?"**  
**A:** "Ada 3 fungsi trigger di `20260825_create_toko_triggers.sql`: (1) `BEFORE INSERT` otomatis mengisi `created_at` dan `updated_at`, (2) `BEFORE UPDATE` otomatis memperbarui `updated_at`, dan (3) `validate_stock_change` pada `BEFORE UPDATE ON alat_musik` yang langsung melempar `RAISE EXCEPTION` jika stok mau diubah menjadi `< 0`."

**Q14: "User Privilege dan `SECURITY DEFINER` itu cara kerjanya gimana di proyek ini?"**  
**A:** "Kami menerapkan *Least Privilege* dengan memisah login DB di `pools.ts`: `toko_customer`, `toko_admin`, dan `toko_auth`. Di `20260831_create_toko_privileges.sql`, semua akses langsung ke tabel fisik dicabut (`REVOKE ALL`). User hanya diberi izin `EXECUTE` ke prosedur/fungsi tertentu yang memakai `SECURITY DEFINER` (dijalankan dengan hak pemilik DB `toko_user`), dan di dalamnya diverifikasi ulang pakai `order_actor(p_token)` agar customer tidak bisa mengakses data milik customer lain."

**Q15: "Apa bukti bahwa `FOR UPDATE` (Row Locking) bekerja saat cancel bersamaan?"**  
**A:** "Jika customer dan admin membatalkan nota yang sama di waktu bersamaan, query `SELECT status ... FOR UPDATE` mengunci baris order tersebut. Request pertama sukses (`200 OK`) dan mengembalikan stok 1 kali. Request kedua yang mengantre akan melihat status sudah `cancelled` lalu ditolak dengan `409 Conflict`, sehingga stok tidak mungkin bertambah dua kali lipat."

**Q16: "Kenapa di proyek ini sama sekali tidak ada `GRANT SELECT` (bahkan ke View sekalipun), semuanya pakai `GRANT EXECUTE`?"**  
**A:** "Karena kami menerapkan *Strict Least Privilege* yang seragam, Pak. Semua role aplikasi (`pelanggan_role`, `admin_role`, `toko_auth`) tidak diberi izin `SELECT`, `INSERT`, `UPDATE`, maupun `DELETE` langsung ke tabel fisik maupun view. View tetap kami pakai sebagai abstraksi query internal (`vw_active_alat_musik`, `vw_monthly_revenue_summary`, `vw_user_sessions`, `vw_all_orders`, `vw_order_details`), lalu seluruh aksesnya dibungkus lewat Function/Procedure `SECURITY DEFINER` (`GRANT EXECUTE`). Hasilnya: aturan hak akses jadi konsisten 100% lewat satu pintu, aplikasi tidak bisa menjalankan query bebas ke tabel/view, dan kalau ke depan perlu tambah filter kepemilikan atau validasi bisnis, cukup ubah isi Function-nya tanpa mengubah `GRANT`/`REVOKE`."

**Q17: "Bun itu apa? Kenapa pakai Bun bukan Node.js?"**  
**A:** "Bun adalah runtime JavaScript/TypeScript sekaligus package manager pengganti Node.js dan npm, Pak. Di proyek ini Bun dipakai untuk menjalankan Express.js + TypeScript secara langsung (`bun dev`), menjalankan skrip migrasi (`bun run migrate`), koneksi ke PostgreSQL pakai driver bawaan `SQL` dari `bun` (otomatis *parameterized query* agar aman dari SQL Injection), dan hashing password `bcrypt` pakai `Bun.password` tanpa perlu install banyak library tambahan."

**Q18: "Sistem login kamu pakai JWT atau Hash? Kenapa token JWT-nya masih disimpan di tabel `user_sessions`?"**  
**A:** "Pakai keduanya plus database session (Stateful JWT), Pak. **Hash (`bcrypt`)** dipakai khusus untuk mengamankan password saat register (`Bun.password.hash`) dan verifikasi saat login (`Bun.password.verify`) karena hash bersifat satu arah dan tidak bisa dikembalikan ke teks asli. Setelah password cocok, server menerbitkan **JWT Token (`HS256`)** pakai library `jose` sebagai kartu akses di header `Authorization: Bearer <token>`. Token itu tetap kami catat di tabel `user_sessions` supaya sistem bisa langsung mematikan token lama saat user **Logout** atau **Login di perangkat baru** (1 akun 1 sesi aktif), yang tidak bisa dilakukan oleh JWT stateless biasa."

**Q19: "Isi JWT kan cuma Base64 yang bisa dibaca orang. Gimana kalau customer ubah `role`-nya di dalam token jadi `admin`?"**  
**A:** "Tidak akan lolos, Pak, karena ada **3 lapis pengaman**. Pertama, JWT ditandatangani pakai `JWT_SECRET` di server (`HS256`), jadi kalau payload diubah 1 huruf saja, `jwtVerify()` di middleware `authenticate` langsung menolak dengan `401 Unauthorized`. Kedua, middleware tetap mengecek token ke database (`get_active_session_by_token`) dan mencocokkan `userId` serta `role` langsung dengan tabel `users`. Ketiga, di PostgreSQL sendiri fungsi `order_actor(token)` juga memverifikasi ulang token aktif sekaligus mencocokkannya dengan akun koneksi DB (`toko_customer` vs `toko_admin`)."
