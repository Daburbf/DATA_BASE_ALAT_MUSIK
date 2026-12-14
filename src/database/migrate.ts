import { connect } from "./db";

const sql = connect(
	process.env.POSTGRES_USER ?? process.env.DB_USER ?? "toko_user",
	process.env.POSTGRES_PASSWORD ?? process.env.DB_PASSWORD,
);

const migrations = [
	"20261214_order_history.sql",
	"20260825_create_toko_triggers.sql",
	"20260827_create_toko_views.sql",
	"20260817_create_toko_function.sql",
	"20260817_create_alat_musik_procedure_function.sql",
	"20260819_create_users_procedure_function.sql",
	"20260824_create_orders_procedure_function.sql",
	"20260831_create_toko_privileges.sql",
];

try {
	await sql.begin(async (tx) => {
		const [db] = await tx`SELECT to_regclass('public.orders') IS NULL AS fresh`;
		if (db.fresh) {
			migrations.unshift("20260817_create_toko_schema.sql", "20260825_create_toko_triggers.sql", "20260817_seed_toko_data.sql");
		}
		for (const name of migrations) {
			console.log(name);
			await tx.file(import.meta.dir + "/migrations/" + name);
		}
	});
} finally {
	await sql.end();
}
