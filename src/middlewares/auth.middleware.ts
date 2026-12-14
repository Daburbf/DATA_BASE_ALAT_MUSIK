/**
 * FILE: src/middlewares/auth.middleware.ts
 * TUJUAN: Middleware autentikasi: verifikasi JWT dan validasi sesi aktif di database.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { AppError } from "@app-types/app-error";
import * as AuthRepository from "@repositories/auth.repository";
import type { NextFunction, Request, Response } from "express";
import { jwtVerify } from "jose";

const secret = new TextEncoder().encode(process.env.JWT_SECRET!);

export async function authenticate(req: Request, res: Response, next: NextFunction) {
	try {
		const authHeader = req.headers.authorization;

		if (!authHeader || !authHeader.startsWith("Bearer ")) {
			return next(new AppError("Unauthorized: Missing or invalid token format", 401));
		}

		const token = authHeader.split(" ")[1];
		if (!token) {
			return next(new AppError("Unauthorized: Missing token", 401));
		}

		const { payload } = await jwtVerify(token, secret);
		const activeSession = await AuthRepository.findActiveSessionByToken(token);

		if (!activeSession) {
			return next(new AppError("Unauthorized: Session expired or logged out", 401));
		}

		// Role dan identitas selalu diambil ulang dari database, bukan dari token,
		// supaya perubahan role atau user yang sudah dihapus langsung berlaku.
		if (
			payload.userId !== activeSession.user_id ||
			payload.role !== activeSession.role
		) {
			return next(new AppError("Unauthorized: Session is no longer valid", 401));
		}

		req.user = {
			userId: activeSession.user_id,
			name: activeSession.name,
			email: activeSession.email,
			role: activeSession.role,
		};
		req.token = token;

		next();
	} catch (error) {
		next(new AppError("Unauthorized: Invalid or expired token", 401));
	}
}

// [TANDA TAMBAH MIDDLEWARE AUTH] Tambahkan aturan autentikasi baru di atas baris ini.
