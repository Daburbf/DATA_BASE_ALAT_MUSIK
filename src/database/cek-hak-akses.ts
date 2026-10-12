import "@config/env";
import { pool } from "@config/db";

type Row = Record<string, string | number | boolean | null>;

async function main(): Promise<void> {
  const me = await pool.query<Row>("SELECT current_user AS u, (SELECT rolsuper FROM pg_roles WHERE rolname = current_user) AS super");
  console.log(`[verify] koneksi sebagai: ${me.rows[0]?.u} (superuser: ${me.rows[0]?.super})\n`);

  // ---- 1. Matriks EXECUTE semua routine di schema public ----
  const routines = await pool.query<Row>(`
    SELECT p.oid::text AS oid, p.proname AS nama,
           pg_get_function_identity_arguments(p.oid) AS args,
           CASE p.prokind WHEN 'f' THEN 'FUNCTION' WHEN 'p' THEN 'PROCEDURE' ELSE p.prokind END AS jenis,
           has_function_privilege('pelanggan_role', p.oid, 'EXECUTE') AS pelanggan,
           has_function_privilege('admin_role', p.oid, 'EXECUTE') AS admin
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prokind IN ('f', 'p')
    ORDER BY p.proname, pg_get_function_identity_arguments(p.oid)
  `);
  console.log("== MATRIKS EXECUTE (public schema) ==");
  console.log("Jenis      | Nama routine (args) | pelanggan_role | admin_role");
  console.log("-----------|---------------------|----------------|------------");
  for (const r of routines.rows) {
    const tag = (r.pelanggan ? "[OK    ]" : "[DITOLAK]").padEnd(14);
    const tagA = r.admin ? "[OK    ]" : "[DITOLAK]";
    console.log(`${String(r.jenis).padEnd(10)} | ${r.nama}(${r.args}) | ${tag} | ${tagA}`);
  }

  // ---- 2. Matriks SELECT semua view ----
  const views = await pool.query<Row>(`
    SELECT table_name AS nama,
           has_table_privilege('pelanggan_role', 'public.' || table_name, 'SELECT') AS pelanggan,
           has_table_privilege('admin_role', 'public.' || table_name, 'SELECT') AS admin
    FROM information_schema.views WHERE table_schema = 'public' ORDER BY 1
  `);
  console.log("\n== MATRIKS SELECT VIEW ==");
  for (const v of views.rows) {
    console.log(
      `${v.nama}: pelanggan_role=${v.pelanggan ? "[OK]" : "[DITOLAK]"} admin_role=${v.admin ? "[OK]" : "[DITOLAK]"}`
    );
  }

  // ---- 3. Live test: SET ROLE betulan, selalu ROLLBACK ----
  console.log("\n== LIVE TEST (SET ROLE + eksekusi, di-ROLLBACK) ==");
  const tests: Array<{ role: string; label: string; sql: string; params?: unknown[]; expect: "OK" | "DITOLAK" }> = [
    { role: "pelanggan_role", label: "fn_hitung_subtotal (read-only)", sql: "SELECT fn_hitung_subtotal(50000, 3) AS hasil", expect: "OK" },
    { role: "pelanggan_role", label: "CALL sp_tambah_stok (admin-only)", sql: "CALL sp_tambah_stok(999999, 1, 1)", expect: "DITOLAK" },
    { role: "pelanggan_role", label: "CALL sp_ubah_stok (admin-only)", sql: "CALL sp_ubah_stok(999999, 0, 1)", expect: "DITOLAK" },
    { role: "pelanggan_role", label: "fn_laporan_penjualan_bulanan (admin-only)", sql: "SELECT * FROM fn_laporan_penjualan_bulanan(10, 2026)", expect: "DITOLAK" },
    { role: "pelanggan_role", label: "SELECT v_katalog_alat", sql: "SELECT * FROM v_katalog_alat LIMIT 1", expect: "OK" },
    { role: "pelanggan_role", label: "SELECT v_daftar_admin (admin-only)", sql: "SELECT * FROM v_daftar_admin LIMIT 1", expect: "DITOLAK" },
    { role: "admin_role", label: "fn_laporan_penjualan_bulanan", sql: "SELECT * FROM fn_laporan_penjualan_bulanan(10, 2026)", expect: "OK" },
    { role: "admin_role", label: "SELECT v_daftar_admin", sql: "SELECT * FROM v_daftar_admin LIMIT 1", expect: "OK" },
  ];

  for (const t of tests) {
    const client = await pool.connect();
    try {
      await client.query("BEGIN");
      await client.query(`SET LOCAL ROLE ${t.role}`);
      const r = await client.query(t.sql, (t.params as unknown[] | undefined) ?? []);
      const mark = t.expect === "OK" ? "sesuai harapan ✅" : "TIDAK SESUAI harapan ⚠️ (lolos, harusnya ditolak)";
      console.log(`[${t.role}] ${t.label}: BERHASIL (${r.rowCount} baris) → ${mark}`);
    } catch (err) {
      const e = err as { code?: string; message?: string };
      const denied = e.code === "42501";
      const mark =
        t.expect === "DITOLAK" && denied
          ? "sesuai harapan ✅ (permission denied)"
          : `PERHATIKAN ⚠️ (code=${e.code}) ${e.message}`;
      console.log(`[${t.role}] ${t.label}: GAGAL → ${mark}`);
      if (e.code === "42501" && /set role/i.test(e.message ?? "")) {
        console.log(
          "   ↳ Hint: DB_USER belum jadi member role itu. Sebagai superuser postgres jalankan:\n" +
            "     GRANT pelanggan_role, admin_role TO <DB_USER>;\n" +
            "   lalu ulangi script ini. (Matriks bagian 1 di atas tetap valid tanpa ini.)"
        );
      }
    } finally {
      try {
        await client.query("ROLLBACK");
      } catch {
        // abaikan
      }
      client.release();
    }
  }

  await pool.end();
  console.log("\n[verify] selesai — semua live test di-ROLLBACK, tidak ada data berubah.");
}

main().catch(async (err) => {
  console.error("[verify] GAGAL:", err);
  try {
    await pool.end();
  } catch {
    // abaikan
  }
  process.exit(1);
});
