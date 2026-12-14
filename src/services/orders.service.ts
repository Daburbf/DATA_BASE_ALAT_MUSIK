import { NotFoundError } from "@app-types/app-error";
import { findOrderById, type OrderSession } from "@repositories/orders.repository";

export { listOrders, checkoutOrder, cancelOrder, completeOrder } from "@repositories/orders.repository";

export async function getOrderById(id: number, session: OrderSession) {
	const order = await findOrderById(id, session);
	if (!order) throw new NotFoundError("Order not found");
	return order;
}
