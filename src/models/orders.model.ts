/**
 * FILE: src/models/orders.model.ts
 * TUJUAN: Schema Zod dan tipe untuk order, order detail, dan payload checkout.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { z } from "zod";

export const orderSchema = z.object({
	id: z
		.number()
		.int()
		.positive(),

	user_id: z
		.number()
		.int()
		.positive(),

	order_date: z.union([z.string(), z.date()]),
	created_at: z.date().nullable().optional(),
	updated_at: z.date().nullable().optional(),
});

export const orderDetailSchema = z.object({
	id: z
		.number()
		.int()
		.positive(),

	order_id: z
		.number()
		.int()
		.positive(),

	alat_id: z
		.number()
		.int()
		.positive(),

	quantity: z
		.number()
		.int()
		.positive("Quantity must be at least 1"),

	price: z.coerce.number().min(0),
	created_at: z.date().nullable().optional(),
	updated_at: z.date().nullable().optional(),
});

export const orderRawRowSchema = z.object({
	order_id: z.number(),
	user_id: z.number(),
	customer_name: z.string().nullable(),
	email: z.string(),
	order_date: z.union([z.string(), z.date()]),
	order_detail_id: z.number().nullable(),
	alat_id: z.number().nullable(),
	name: z.string().nullable(),
	quantity: z.number().nullable(),
	price: z.coerce.number().nullable(),
	total_price: z.coerce.number().nullable(),
});

export const orderWithDetailsSchema = z.object({
	order_id: z.number(),
	user_id: z.number(),
	customer_name: z.string().nullable(),
	email: z.string(),
	order_date: z.union([z.string(), z.date()]),

	items: z.array(
		z.object({
			order_detail_id: z.number(),
			alat_id: z.number(),
			name: z.string(),
			quantity: z.number(),
			price: z.number(),
			total_price: z.number(),
		}),
	),
});

export const createOrderItemSchema = z.object({
	alat_id: z
		.number()
		.int()
		.positive("Alat ID must be greater than 0"),

	quantity: z
		.number()
		.int()
		.min(1, "Quantity must be at least 1"),
});

export const createOrderSchema = z.object({
	items: z
		.array(createOrderItemSchema)
		.min(1, "Order must contain at least one item"),
});

export const orderIdParamSchema = z.object({
	id: z.coerce
		.number()
		.int()
		.positive("ID must be a positive integer"),
});

export type Order = {
	order_id: number;
	user_id: number;
	customer_name: string | null;
	email: string;
	order_date: string | Date;
	total_items: number;
	total_price: number;
};
export type OrderDetail = z.infer<typeof orderDetailSchema>;
export type OrderRawRow = z.infer<typeof orderRawRowSchema>;
export type OrderWithDetails = z.infer<typeof orderWithDetailsSchema>;
export type CreateOrderItemDto = z.infer<typeof createOrderItemSchema>;
export type CreateOrderDto = z.infer<typeof createOrderSchema>;
export type OrderIdParams = z.infer<typeof orderIdParamSchema>;

// [TANDA TAMBAH MODEL ORDER] Tambahkan schema/tipe order baru di atas baris ini.
