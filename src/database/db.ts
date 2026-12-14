import { SQL } from "bun";

export function connect(username: string, password: string | undefined) {
	if (!password) throw new Error(`Password database belum diatur untuk ${username}`);

	return new SQL({
		adapter: "postgres",
		hostname: process.env.POSTGRES_HOST ?? process.env.DB_HOST ?? "localhost",
		port: Number(process.env.POSTGRES_PORT ?? process.env.DB_PORT ?? 5432),
		database: process.env.POSTGRES_DB ?? process.env.DB_NAME ?? "toko_alat_musik",
		username,
		password,
	});
}
