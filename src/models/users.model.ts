/**
 * FILE: src/models/users.model.ts
 * TUJUAN: Schema Zod dan tipe untuk user serta public user.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { z } from "zod";

export const userSchema = z.object({
	id: z
		.number()
		.int()
		.positive(),

	name: z.string().nullable().optional(),

	email: z
		.string()
		.trim()
		.email("Invalid email address")
		.min(1, "Email cannot be empty")
		.max(255, "Email maximum length is 255 characters"),

	password: z
		.string()
		.min(1, "Password cannot be empty")
		.max(255, "Password maximum length is 255 characters"),

	role: z.enum(["admin", "customer"]),

	created_at: z.date().nullable().optional(),
	updated_at: z.date().nullable().optional(),
});

export const publicUserSchema = userSchema.omit({
	password: true,
});

export const createUserSchema = userSchema.omit({
	id: true,
	created_at: true,
	updated_at: true,
});

export const updateUserSchema = userSchema
	.omit({
		id: true,
		created_at: true,
		updated_at: true,
	})
	.partial();

export const userIdParamSchema = z.object({
	id: z.coerce
		.number()
		.int()
		.positive(),
});

export type User = z.infer<typeof userSchema>;
export type PublicUser = z.infer<typeof publicUserSchema>;
export type CreateUserDto = z.infer<typeof createUserSchema>;
export type UpdateUserDto = z.infer<typeof updateUserSchema>;
export type UserIdParams = z.infer<typeof userIdParamSchema>;

// [TANDA TAMBAH MODEL USER] Tambahkan schema/tipe user baru di atas baris ini.
