/**
 * FILE: src/services/alat-musik.service.ts
 * TUJUAN: Logika bisnis alat musik: list, detail, create, update, delete/restore.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type { AlatMusik, CreateAlatMusikDto, UpdateAlatMusikDto } from "@models/alat-musik.model";
import { NotFoundError } from "@app-types/app-error";
import * as AlatMusikRepository from "@repositories/alat-musik.repository";

export async function getAllAlatMusik(category?: string): Promise<AlatMusik[]> {
	return await AlatMusikRepository.findAllAlatMusik(category);
}

export async function getAlatMusikById(id: number): Promise<AlatMusik> {
	const alat = await AlatMusikRepository.findAlatMusikById(id);

	if (!alat) {
		throw new NotFoundError("Alat musik not found");
	}

	return alat;
}

export async function createAlatMusik(data: CreateAlatMusikDto): Promise<AlatMusik> {
	return await AlatMusikRepository.insertAlatMusik(data);
}

export async function updateAlatMusik(id: number, data: UpdateAlatMusikDto): Promise<AlatMusik> {
	const alat = await AlatMusikRepository.updateAlatMusikById(id, data);

	if (!alat) {
		throw new NotFoundError("Alat musik not found");
	}

	return alat;
}

export async function deleteAlatMusik(id: number): Promise<string> {
	const message = await AlatMusikRepository.deleteAlatMusikById(id);

	if (!message) {
		throw new NotFoundError("Alat musik not found");
	}

	return message;
}

// [TANDA TAMBAH SERVICE ALAT MUSIK] Tambahkan logika alat musik baru di atas baris ini.
