/**
 * FILE: src/services/orders.service.ts
 * TUJUAN: Logika bisnis pesanan: scoping customer, cek kepemilikan, checkout, dan cancel.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type { CreateOrderDto, Order, OrderWithDetails } from "@models/orders.model";
import { ForbiddenError, NotFoundError } from "@app-types/app-error";
import * as OrdersRepository from "@repositories/orders.repository";

export async function getAllOrders(): Promise<Order[]> {
	return await OrdersRepository.findAllOrders();
}

export async function getOrderById(
	id: number,
	requestingUserId: number,
	requestingUserRole: string,
): Promise<OrderWithDetails> {
	const order = await OrdersRepository.findOrderById(id);

	if (!order) {
		throw new NotFoundError("Order not found");
	}

	if (requestingUserRole === "customer" && order.user_id !== requestingUserId) {
		throw new ForbiddenError("Forbidden: you can only view your own orders");
	}

	return order;
}

export async function getOrdersByUserId(userId: number): Promise<Order[]> {
	return await OrdersRepository.findOrdersByUserId(userId);
}

export async function checkoutOrder(userId: number, data: CreateOrderDto): Promise<number> {
	return await OrdersRepository.createOrderCheckout(userId, data);
}

export async function cancelOrder(
	userId: number,
	orderId: number,
	userRole: string,
): Promise<string> {
	const order = await OrdersRepository.findOrderById(orderId);

	if (!order) {
		throw new NotFoundError("Order not found");
	}

	if (userRole === "customer" && order.user_id !== userId) {
		throw new ForbiddenError("Forbidden: you can only cancel your own orders");
	}

	return await OrdersRepository.cancelOrderById(userId, orderId);
}

// [TANDA TAMBAH SERVICE ORDER] Tambahkan logika order baru di atas baris ini.
