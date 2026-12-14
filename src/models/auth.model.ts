/**
 * FILE: src/models/auth.model.ts
 * TUJUAN: Schema Zod dan tipe untuk request/response autentikasi.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { z } from "zod";
import { publicUserSchema } from "./users.model";

export const registerSchema = z
	.object({
		name: z.string().optional(),
		email: z
			.string()
			.trim()
			.email("Invalid email address")
			.min(1, "Email cannot be empty")
			.max(255, "Email maximum length is 255 characters"),

		password: z
			.string()
			.min(6, "Password must be at least 6 characters")
			.max(255, "Password maximum length is 255 characters"),

		confirmPassword: z
			.string()
			.optional(),
	})
	.refine((data) => !data.confirmPassword || data.password === data.confirmPassword, {
		message: "Passwords do not match",
		path: ["confirmPassword"],
	});

export const loginSchema = z.object({
	email: z
		.string()
		.trim()
		.email("Invalid email address")
		.min(1, "Email cannot be empty")
		.max(255, "Email maximum length is 255 characters"),

	password: z.string().min(1, "Password cannot be empty"),
});

export const loginResponseSchema = z.object({
	user: publicUserSchema,
	token: z.string(),
});

export type RegisterDto = z.infer<typeof registerSchema>;
export type LoginDto = z.infer<typeof loginSchema>;
export type LoginResponse = z.infer<typeof loginResponseSchema>;

// [TANDA TAMBAH MODEL AUTH] Tambahkan schema/tipe auth baru di atas baris ini.
