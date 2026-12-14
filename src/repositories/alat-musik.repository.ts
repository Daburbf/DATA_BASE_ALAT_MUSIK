/**
 * FILE: src/repositories/alat-musik.repository.ts
 * TUJUAN: Akses database alat musik: view katalog dan procedure CRUD/soft-delete.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type { AlatMusik, CreateAlatMusikDto, UpdateAlatMusikDto } from "@models/alat-musik.model";
import { sql } from "../database/db";

function mapAlatMusik(row: AlatMusik): AlatMusik {
	return { ...row, price: Number(row.price) };
}

export async function findAllAlatMusik(category?: string): Promise<AlatMusik[]> {
	const rows = category
		? await sql<AlatMusik[]>`SELECT * FROM vw_active_alat_musik WHERE LOWER(category) = LOWER(${category})`
		: await sql<AlatMusik[]>`SELECT * FROM vw_active_alat_musik`;

	return rows.map(mapAlatMusik);
}

export async function findAlatMusikById(id: number): Promise<AlatMusik | null> {
	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${id})`;
	return alat ? mapAlatMusik(alat) : null;
}

export async function insertAlatMusik(data: CreateAlatMusikDto): Promise<AlatMusik> {
	const [result] = await sql<{ p_alat_id: number }[]>`
		CALL create_alat_musik(
			${data.name},
			${data.category},
			${data.brand},
			${data.price},
			${data.stock_quantity},
			NULL
		)
	`;

	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${result!.p_alat_id})`;
	return mapAlatMusik(alat!);
}

export async function updateAlatMusikById(
	id: number,
	data: UpdateAlatMusikDto,
): Promise<AlatMusik | null> {
	await sql`CALL update_alat_musik(${id}, ${data.name ?? null}, ${data.category ?? null}, ${data.brand ?? null}, ${data.price ?? null}, ${data.stock_quantity ?? null}, ${data.is_active ?? null})`;
	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${id})`;
	return alat ? mapAlatMusik(alat) : null;
}

export async function deleteAlatMusikById(id: number): Promise<string | null> {
	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${id})`;
	if (!alat) return null;

	const [result] = await sql<{ p_result: string }[]>`
		CALL delete_alat_musik(${id}, NULL)
	`;

	return result?.p_result ?? "Alat musik deleted";
}

// [TANDA TAMBAH QUERY ALAT MUSIK] Tambahkan query/procedure alat musik baru di atas baris ini.
