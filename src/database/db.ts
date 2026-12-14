/**
 * FILE: src/database/db.ts
 * TUJUAN: Koneksi PostgreSQL memakai Bun SQL dan helper transaksi withTransaction.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { SQL } from "bun";

export const sql = new SQL({
	adapter: "postgres",
	hostname: process.env.POSTGRES_HOST ?? process.env.DB_HOST ?? "localhost",
	port: Number(process.env.POSTGRES_PORT ?? process.env.DB_PORT ?? 5432),
	username: process.env.POSTGRES_USER ?? process.env.DB_USER ?? "toko_user",
	password: process.env.POSTGRES_PASSWORD ?? process.env.DB_PASSWORD,
	database: process.env.POSTGRES_DB ?? process.env.DB_NAME ?? "toko_alat_musik",
});

export type ReservedSQL = Awaited<ReturnType<typeof sql.reserve>>;

/**
 * Executes a callback inside an explicit PostgreSQL transaction
 * (`BEGIN` -> callback -> `COMMIT`, or `ROLLBACK` on error).
 */
export async function withTransaction<T>(
	fn: (tx: ReservedSQL) => Promise<T>,
): Promise<T> {
	const tx = await sql.reserve();
	try {
		await tx`BEGIN`;
		const result = await fn(tx);
		await tx`COMMIT`;
		return result;
	} catch (error) {
		try {
			await tx`ROLLBACK`;
		} catch (rollbackError) {
			console.error("Failed to rollback transaction:", rollbackError);
		}
		throw error;
	} finally {
		tx.release();
	}
}

// [TANDA TAMBAH HELPER DATABASE] Tambahkan helper database baru di atas baris ini.
