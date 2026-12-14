import type { CreateOrderDto, Order, OrderRawRow, OrderWithDetails } from "@models/orders.model";
import { adminSql, customerSql } from "../database/pools";

export type OrderSession = { token: string; role: string };

function connection(session: OrderSession) {
	return session.role === "admin" ? adminSql : customerSql;
}

export async function listOrders(session: OrderSession): Promise<Order[]> {
	const sql = connection(session);
	const rows = await sql<Order[]>`SELECT * FROM list_orders(${session.token})`;
	return rows.map((row) => ({
		...row,
		total_items: Number(row.total_items),
		total_price: Number(row.total_price),
	}));
}

export async function findOrderById(id: number, session: OrderSession): Promise<OrderWithDetails | null> {
	const sql = connection(session);
	const rows = await sql<OrderRawRow[]>`
		SELECT order_id, user_id, customer_name, customer_email AS email,
				 order_date, status, cancelled_at, order_detail_id, alat_id,
				 name, quantity, price, subtotal AS total_price
		FROM get_order_by_id(${session.token}, ${id})
	`;

	if (!rows[0]) {
		return null;
	}

	const order: OrderWithDetails = {
		order_id: rows[0].order_id,
		user_id: rows[0].user_id,
		customer_name: rows[0].customer_name,
		order_date: rows[0].order_date,
		status: rows[0].status,
		cancelled_at: rows[0].cancelled_at,
		email: rows[0].email,
		items: [],
	};

	for (const row of rows) {
		if (row.order_detail_id !== null && row.alat_id !== null) {
			order.items.push({
				order_detail_id: row.order_detail_id,
				alat_id: row.alat_id,
				name: row.name ?? "Alat Musik",
				quantity: Number(row.quantity),
				price: Number(row.price),
				total_price: Number(row.total_price),
			});
		}
	}

	return order;
}

export async function checkoutOrder(token: string, data: CreateOrderDto): Promise<number> {
	const [order] = await customerSql<{ p_order_id: number }[]>`
		CALL process_order_checkout(${token}, ${data.items}::jsonb, NULL)
	`;
	return order!.p_order_id;
}

export async function cancelOrder(id: number, session: OrderSession) {
	const sql = connection(session);
	await sql`CALL process_order_cancel(${session.token}, ${id})`;
}

export async function completeOrder(id: number, token: string) {
	await adminSql`CALL complete_order(${token}, ${id})`;
}
