require('dotenv').config();
const { Client } = require('pg');

async function main() {
  const c = new Client({
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT),
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
  });
  await c.connect();

  const fns = await c.query(
    "SELECT proname, pg_get_function_identity_arguments(oid) AS args, pg_get_function_result(oid) AS result, prokind FROM pg_proc WHERE proname = 'fn_checkout_pembelian'"
  );
  console.log('FUNCS:' + JSON.stringify(fns.rows, null, 2));

  await c.query('BEGIN');
  try {
    const items = JSON.stringify([{ alat_id: 1, jumlah: 1 }]);
    console.log('Trying checkout with items=' + items);
    const r = await c.query('SELECT * FROM fn_checkout_pembelian($1, $2::jsonb)', [1, items]);
    console.log('CHECKOUT-OK:' + JSON.stringify(r.rows));
  } catch (e) {
    console.error('CHECKOUT-ERR code=' + e.code + ' msg=' + e.message + ' pos=' + e.position);
  } finally {
    await c.query('ROLLBACK');
  }
  await c.end();
}

main().catch((e) => { console.error('FATAL:' + e.message); process.exit(1); });
