import { SQL } from "bun";

const sql = new SQL({
  adapter: "postgres",
  hostname: "localhost",
  port: 5432,
  username: "toko_user",
  password: "TokoMusik123",
  database: "toko_alat_musik"
});

async function run() {
  await sql.unsafe(`
    CREATE OR REPLACE PROCEDURE sp_demo_commit(p_name VARCHAR)
    LANGUAGE plpgsql
    AS $$
    BEGIN
      IF p_name = 'fail' THEN
        ROLLBACK;
        RAISE EXCEPTION 'Simulated failure';
      END IF;

      INSERT INTO alat_musik (name, category, brand, price, stock_quantity)
      VALUES (p_name, 'Demo', 'Demo', 1000, 1);
      
      COMMIT;
    END;
    $$;
  `);

  console.log("Procedure sp_demo_commit created.");

  try {
    await sql.unsafe(`CALL sp_demo_commit('Item 1')`);
    console.log("Success with Item 1!");
  } catch (e: any) {
    console.error("Failed with Item 1:", e);
  }

  try {
    await sql.unsafe(`CALL sp_demo_commit('fail')`);
    console.log("Success with fail (unexpected)!");
  } catch (e: any) {
    console.log("Failed as expected with fail:", e.message);
  }

  await sql.unsafe(`DELETE FROM alat_musik WHERE name = 'Item 1'; DROP PROCEDURE sp_demo_commit;`);
  await sql.end();
}

run().catch(console.error);
