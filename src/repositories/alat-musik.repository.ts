import type { AlatMusik, CreateAlatMusikDto, UpdateAlatMusikDto } from "@models/alat-musik.model";
import { sql } from "../database/db";

export async function findAllAlatMusik(category?: string): Promise<AlatMusik[]> {
	if (category) {
		return await sql<AlatMusik[]>`SELECT * FROM vw_all_alat_musik WHERE LOWER(category) = LOWER(${category})`;
	}
	return await sql<AlatMusik[]>`SELECT * FROM vw_all_alat_musik`;
}

export async function findAlatMusikById(id: number): Promise<AlatMusik | null> {
	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${id})`;
	return alat ?? null;
}

export async function insertAlatMusik(data: CreateAlatMusikDto): Promise<AlatMusik> {
	const reserved = await sql.reserve();
	try {
		await reserved`CALL create_alat_musik(${data.name}, ${data.category}, ${data.brand}, ${data.price}, ${data.stock_quantity})`;
		const [alat] = await reserved<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(LASTVAL()::INT)`;
		return alat!;
	} finally {
		reserved.release();
	}
}

export async function updateAlatMusikById(
	id: number,
	data: UpdateAlatMusikDto,
): Promise<AlatMusik | null> {
	await sql`CALL update_alat_musik(${id}, ${data.name ?? null}, ${data.category ?? null}, ${data.brand ?? null}, ${data.price ?? null}, ${data.stock_quantity ?? null})`;
	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${id})`;
	return alat ?? null;
}

export async function deleteAlatMusikById(id: number): Promise<AlatMusik | null> {
	const [alat] = await sql<AlatMusik[]>`SELECT * FROM get_alat_musik_by_id(${id})`;
	if (!alat) return null;
	await sql`CALL delete_alat_musik(${id})`;
	return alat;
}
