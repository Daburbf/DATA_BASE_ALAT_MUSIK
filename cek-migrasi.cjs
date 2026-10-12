require("dotenv").config();
const { Client } = require("pg");

async function main() {
  const c = new Client({
    host: process.env.DB_HOST || "localhost",
    port: Number(process.env.DB_PORT) || 5432,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
  });
  await c.connect();
  const m = await c.query("SELECT filename FROM schema_migrations ORDER BY 1");
  console.log("TERCATAT (" + m.rows.length + "):");
  for (const r of m.rows) console.log(" - " + r.filename);
  const roles = await c.query("SELECT rolname FROM pg_roles WHERE rolname IN ('pelanggan_role','admin_role') ORDER BY 1");
  console.log("ROLE: " + roles.rows.map((x) => x.rolname).join(","));
  await c.end();
}

main().catch((e) => {
  console.log("GAGAL: " + e.message);
  process.exit(1);
});
