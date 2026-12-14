/**
 * FILE: src/controllers/alat-musik.controller.ts
 * TUJUAN: Controller alat musik: validasi request lalu panggil service CRUD.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import {
	alatMusikIdParamSchema,
	createAlatMusikSchema,
	updateAlatMusikSchema,
} from "@models/alat-musik.model";
import {
	getAllAlatMusik,
	getAlatMusikById,
	createAlatMusik,
	updateAlatMusik,
	deleteAlatMusik,
} from "@services/alat-musik.service";
import { ValidationError } from "@app-types/app-error";
import { asyncHandler } from "@lib/async-handler";
import type { Request, Response } from "express";

export const index = asyncHandler(async (req: Request, res: Response) => {
	const category = typeof req.query.category === "string" ? req.query.category : undefined;
	const alat = await getAllAlatMusik(category);

	res.status(200).json({
		success: true,
		message: "Get alat musik success",
		data: alat,
	});
});

export const show = asyncHandler(async (req: Request, res: Response) => {
	const result = alatMusikIdParamSchema.safeParse(req.params);

	if (!result.success) {
		throw new ValidationError("Invalid alat musik ID");
	}

	const alat = await getAlatMusikById(result.data.id);

	res.status(200).json({
		success: true,
		message: "Get alat musik success",
		data: alat,
	});
});

export const create = asyncHandler(async (req: Request, res: Response) => {
	const result = createAlatMusikSchema.safeParse(req.body);

	if (!result.success) {
		throw new ValidationError("Validation failed");
	}

	const alat = await createAlatMusik(result.data);

	res.status(201).json({
		success: true,
		message: "Create alat musik success",
		data: alat,
	});
});

export const update = asyncHandler(async (req: Request, res: Response) => {
	const resultParams = alatMusikIdParamSchema.safeParse(req.params);
	const resultBody = updateAlatMusikSchema.safeParse(req.body);

	if (!resultParams.success) {
		throw new ValidationError("Invalid alat musik ID");
	}

	if (!resultBody.success) {
		throw new ValidationError("Validation failed");
	}

	const alat = await updateAlatMusik(resultParams.data.id, resultBody.data);

	res.status(200).json({
		success: true,
		message: "Update alat musik success",
		data: alat,
	});
});

export const destroy = asyncHandler(async (req: Request, res: Response) => {
	const result = alatMusikIdParamSchema.safeParse(req.params);

	if (!result.success) {
		throw new ValidationError("Invalid alat musik ID");
	}

	const message = await deleteAlatMusik(result.data.id);

	res.status(200).json({
		success: true,
		message,
	});
});

// [TANDA TAMBAH CONTROLLER ALAT MUSIK] Tambahkan handler alat musik baru di atas baris ini.
