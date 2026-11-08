import { SQL } from "bun";

export const sql = new SQL({
	adapter: "postgres",
	hostname: process.env.POSTGRES_HOST ?? process.env.DB_HOST ?? "localhost",
	port: Number(process.env.POSTGRES_PORT ?? process.env.DB_PORT ?? 5432),
	username: process.env.POSTGRES_USER ?? process.env.DB_USER ?? "toko_user",
	password: process.env.POSTGRES_PASSWORD ?? process.env.DB_PASSWORD ?? "TokoMusik123",
	database: process.env.POSTGRES_DB ?? process.env.DB_NAME ?? "toko_alat_musik",
});
