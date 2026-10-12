//diagnostik koneksi DB — tidak menampilkan password, hanya host/port/user/db + error detail.
import dotenv from "dotenv";
import { Client } from "pg";

dotenv.config();

const cfg = {
  host: process.env.DB_HOST || "localhost (default)",
  port: process.env.DB_PORT || "5432 (default)",
  user: process.env.DB_USER || "(KOSONG — .env belum diisi?)",
  db: process.env.DB_NAME || "(KOSONG — .env belum diisi?)",
  passSet: Boolean(process.env.DB_PASSWORD),
};
console.log("[diag] config dotenv:", JSON.stringify(cfg));

const err: unknown = (await import("fs").then(() => null).catch(() => null));
void err;

for (const port of [Number(process.env.DB_PORT) || 5432, 5432, 5433]) {
  const c = new Client({
    host: process.env.DB_HOST || "localhost",
    port,
    user: process.env.DB_USER || "toko_user",
    password: process.env.DB_PASSWORD || "",
    database: process.env.DB_NAME || "toko_alat_musik",
    connectionTimeoutMillis: 3000,
  });
  try {
    await c.connect();
    const r = await c.query("SELECT current_user, current_database()");
    console.log(`[diag] port ${port}: OK`, JSON.stringify(r.rows[0]));
    await c.end();
    break;
  } catch (e) {
    const er = e as { code?: string; message?: string; cause?: unknown; errors?: unknown };
    console.log(`[diag] port ${port}: GAGAL code=${er.code} msg=${er.message}`);
    if (er.errors) console.log("       errors:", JSON.stringify(er.errors, null, 2).slice(0, 1000));
    try {
      await c.end();
    } catch {
      // abaikan
    }
  }
}
