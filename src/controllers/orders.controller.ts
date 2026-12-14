// Handler pesanan: lihat, checkout, dan batalkan.

import { createOrderSchema, orderIdParamSchema } from "@models/orders.model";
import { ValidationError } from "@app-types/app-error";
import { getAuthUser } from "@services/auth.service";
import {
	listOrders,
	getOrderById,
	completeOrder,
	cancelOrder,
	checkoutOrder,
} from "@services/orders.service";
import { asyncHandler } from "@lib/async-handler";
import type { Request, Response } from "express";

function session(req: Request) {
	return { role: getAuthUser(req).role, token: req.token! };
}

function orderId(req: Request) {
	const result = orderIdParamSchema.safeParse(req.params);
	if (!result.success) throw new ValidationError("Invalid order ID");
	return result.data.id;
}

export const index = asyncHandler(async (req: Request, res: Response) => {
	const data = await listOrders(session(req));
	res.json({ success: true, message: "Get orders success", data });
});

export const show = asyncHandler(async (req: Request, res: Response) => {
	const data = await getOrderById(orderId(req), session(req));
	res.json({ success: true, message: "Get order by ID success", data });
});

export const checkoutOrderHandler = asyncHandler(async (req: Request, res: Response) => {
	const result = createOrderSchema.safeParse(req.body);
	if (!result.success) throw new ValidationError("Invalid order data");

	const id = await checkoutOrder(session(req).token, result.data);
	res.status(201).json({
		success: true,
		message: "Checkout successful",
		data: { order_id: id, status: "pending" },
	});
});

export const cancelOrderHandler = asyncHandler(async (req: Request, res: Response) => {
	const id = orderId(req);
	await cancelOrder(id, session(req));
	res.json({ success: true, message: `Order ${id} canceled successfully` });
});

export const completeOrderHandler = asyncHandler(async (req: Request, res: Response) => {
	await completeOrder(orderId(req), session(req).token);
	res.json({ success: true, message: "Order completed" });
});
