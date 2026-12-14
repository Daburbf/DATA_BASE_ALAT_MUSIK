/**
 * FILE: src/middlewares/error.middleware.ts
 * TUJUAN: Middleware error: memetakan AppError dan error PostgreSQL ke HTTP response.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type { NextFunction, Request, Response } from "express";
import { AppError } from "@app-types/app-error";

interface PostgresErrorLike extends Error {
	errno?: string;
	code?: string;
	detail?: string;
}

function mapPostgresError(err: PostgresErrorLike): { statusCode: number; message: string } | null {
	const pgCode = err.errno ?? err.code;
	if (!pgCode) return null;

	if (pgCode === "23505") {
		return { statusCode: 409, message: err.detail || "Resource already exists" };
	}

	if (pgCode === "23503") {
		return {
			statusCode: 409,
			message: "Cannot complete operation because the record is still referenced by related data",
		};
	}

	if (pgCode === "22P02" || pgCode === "23502" || pgCode === "23514") {
		return { statusCode: 400, message: err.message };
	}

	// PL/pgSQL RAISE EXCEPTION
	if (pgCode === "P0001") {
		const lower = err.message.toLowerCase();
		if (lower.includes("not found") || lower.includes("does not exist")) {
			return { statusCode: 404, message: err.message };
		}
		return { statusCode: 400, message: err.message };
	}

	return null;
}

export function errorHandler(
	err: Error,
	req: Request,
	res: Response,
	next: NextFunction,
) {
	if (process.env.NODE_ENV !== "production") {
		console.error(`[ERROR] ${req.method} ${req.originalUrl}`);
		console.error(err.stack);
	}

	if (err instanceof AppError) {
		return res.status(err.statusCode).json({
			success: false,
			message: err.message,
		});
	}

	const mappedPg = mapPostgresError(err as PostgresErrorLike);
	if (mappedPg) {
		return res.status(mappedPg.statusCode).json({
			success: false,
			message: mappedPg.message,
		});
	}

	return res.status(500).json({
		success: false,
		message:
			process.env.NODE_ENV === "production" ? "Internal Server Error" : err.message,
	});
}

export function notFoundHandler(req: Request, res: Response) {
	return res.status(404).json({
		success: false,
		message: `Route ${req.method} ${req.originalUrl} not found`,
	});
}

// [TANDA TAMBAH ERROR MAPPING] Tambahkan pemetaan error baru di atas baris ini.
