import assert from "node:assert/strict";
import { connect } from "../src/database/db";

if (!process.env.DB_NAME?.endsWith("_test") || process.env.POSTGRES_DB) {
	throw new Error("Gunakan database uji terpisah dengan akhiran _test");
}

const owner = connect(process.env.DB_USER!, process.env.DB_PASSWORD);
const customer = connect("toko_customer", process.env.DB_CUSTOMER_PASSWORD);
const base = "http://localhost:35129/api/v1";
const server = Bun.spawn(["bun", "src/app.ts"], {
	env: { ...process.env, PORT: "35129", NODE_ENV: "production" },
	stdout: "pipe",
});

async function request(path: string, token = "", method = "GET", body?: object) {
	return fetch(base + path, {
		method,
		headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});
}

async function data(response: Response) {
	const result = await response.json() as { data: any; message: string };
	assert.ok(response.ok, result.message);
	return result.data;
}

async function login(admin = false) {
	const email = crypto.randomUUID() + "@example.com";
	const credentials = { email, password: crypto.randomUUID() };
	await data(await request("/auth/register", "", "POST", credentials));
	if (admin) await owner`UPDATE users SET role = 'admin' WHERE email = ${email}`;
	return (await data(await request("/auth/login", "", "POST", credentials))).token;
}

try {
	await server.stdout.getReader().read();
	const a = await login();
	assert.equal((await request("/auth/login", a, "POST", {
        email: "admin@tokomusik.com", password: "admin123",
    })).status, 409);
    const b = await login();
	const admin = await login(true);
	assert.equal((await request("/auth/login", admin, "POST", {
        email: "budi@tokomusik.com", password: "rahasia123",
    })).status, 409);
    const stock = async () => (await data(await request("/alat-musik/1"))).stock_quantity;
	const revenue = async () => (await data(await request("/reports/revenue", admin)))
		.reduce((sum: number, row: { total_revenue: number }) => sum + row.total_revenue, 0);

	await assert.rejects(async () => await customer`SELECT * FROM vw_all_orders`, /permission denied/);
	await assert.rejects(async () => await customer`SELECT * FROM users`, /permission denied/);
	await assert.rejects(async () => await customer`SELECT * FROM list_orders(${admin})`, /Invalid session/);
	const before = await stock();
	const initial = await revenue();
	const items = [{ alat_id: 1, quantity: 2 }, { alat_id: 1, quantity: 3 }];
	const bad = [...items, { alat_id: 2, quantity: 999999 }];
	assert.equal((await request("/orders", a, "POST", { items: bad })).status, 400);
	assert.equal(await stock(), before);
	assert.deepEqual(await data(await request("/orders", a)), []);

	const order = await data(await request("/orders", a, "POST", { items }));
	const path = "/orders/" + order.order_id;
	const detail = await data(await request(path, a));
	assert.equal(detail.items.length, 1);
	assert.equal(detail.items[0].quantity, 5);
	assert.equal(detail.status, "pending");
	assert.equal(await stock(), before - 5);
	assert.equal(await revenue(), initial);
	assert.deepEqual(await data(await request("/orders", b)), []);
	assert.equal((await request(path, b)).status, 404);
	assert.equal((await request(path, b, "DELETE")).status, 404);
	assert.equal((await request(path + "/complete", a, "PATCH")).status, 403);
	await data(await request(path + "/complete", admin, "PATCH"));
	assert.equal(await revenue(), initial + detail.items[0].total_price);
	const results = await Promise.all([a, admin].map(token => request(path, token, "DELETE")));
	assert.deepEqual(results.map(r => r.status).sort(), [200, 409]);
	const history = await data(await request(path, a));
	assert.equal(history.status, "cancelled");
	assert.ok(history.cancelled_at);
	assert.deepEqual(history.items, detail.items);
	assert.equal(await stock(), before);
	assert.equal(await revenue(), initial);
	await data(await request("/auth/logout", a, "POST"));
	await assert.rejects(async () => await customer`SELECT * FROM list_orders(${a})`, /Invalid session/);
	console.log("Order integration OK");
} finally {
	server.kill();
	await Promise.all([owner.end(), customer.end()]);
}
