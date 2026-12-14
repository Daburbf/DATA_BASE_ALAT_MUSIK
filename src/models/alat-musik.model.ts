/**
 * FILE: src/models/alat-musik.model.ts
 * TUJUAN: Schema Zod dan tipe untuk alat musik, create, update, dan parameter ID.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { z } from "zod";

export const alatMusikSchema = z.object({
	id: z
		.number()
		.int()
		.positive(),

	name: z
		.string()
		.trim()
		.min(1, "Name cannot be empty")
		.max(255, "Name maximum length is 255 characters"),

	category: z
		.string()
		.trim()
		.min(1, "Category cannot be empty")
		.max(100, "Category maximum length is 100 characters"),

	brand: z
		.string()
		.trim()
		.min(1, "Brand cannot be empty")
		.max(100, "Brand maximum length is 100 characters"),

	price: z.coerce.number().min(0, "Price cannot be negative"),

	stock_quantity: z.coerce
		.number()
		.int()
		.min(0, "Stock quantity cannot be negative"),

	is_active: z.boolean(),

	updated_at: z.date().optional(),
	created_at: z.date().optional(),
});

export const createAlatMusikSchema = alatMusikSchema.omit({
	id: true,
	is_active: true,
	updated_at: true,
	created_at: true,
});

export const updateAlatMusikSchema = alatMusikSchema
	.omit({ id: true, updated_at: true, created_at: true })
	.partial();

export const alatMusikIdParamSchema = z.object({
	id: z.coerce
		.number()
		.int()
		.positive("ID must be a positive integer"),
});

export type AlatMusik = z.infer<typeof alatMusikSchema>;
export type CreateAlatMusikDto = z.infer<typeof createAlatMusikSchema>;
export type UpdateAlatMusikDto = z.infer<typeof updateAlatMusikSchema>;
export type AlatMusikIdParams = z.infer<typeof alatMusikIdParamSchema>;

// [TANDA TAMBAH MODEL ALAT MUSIK] Tambahkan schema/tipe alat musik baru di atas baris ini.
