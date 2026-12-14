/**
 * FILE: src/database/migrate.ts
 * TUJUAN: Menjalankan file migrasi berurutan; urutan penting: schema, trigger, seed, lalu object SQL.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { sql } from "./db";

const migrationFiles = [
   "./src/database/migrations/20260817_create_toko_schema.sql",
   "./src/database/migrations/20260825_create_toko_triggers.sql",
   "./src/database/migrations/20260817_seed_toko_data.sql",
   "./src/database/migrations/20260817_create_toko_function.sql",
   "./src/database/migrations/20260817_create_alat_musik_procedure_function.sql",
   "./src/database/migrations/20260819_create_users_procedure_function.sql",
   "./src/database/migrations/20260824_create_orders_procedure_function.sql",
   "./src/database/migrations/20260827_create_toko_views.sql",
   "./src/database/migrations/20260831_create_toko_privileges.sql"
];

async function migrate() {
   try {
      console.log("Starting database migrations...\n");

      for (const filePath of migrationFiles) {
         const fileName = filePath.split("/").pop();
         console.log(`Executing: ${fileName}`);
         await sql.file(filePath);
         console.log(`Success: ${fileName}\n`);
      }

      console.log("All migrations finished successfully!");
   } catch (error) {
      console.error("Migration failed:", error);
      process.exitCode = 1;
   } finally {
      await sql.end();
      process.exit();
   }
}

migrate();

// [TANDA TAMBAH MIGRASI] Tambahkan file migrasi baru ke array migrationFiles sesuai urutan dependency.
