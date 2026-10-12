import { pool } from "@config/db";
import type { AlatDto, DaftarAlat, KatalogAlat } from "@models/alat.model";
import { sqlDecimal, sqlInt, sqlString } from "@utils/sql-literal";

export async function findKatalogAlat(kategoriId?: number): Promise<KatalogAlat[]> {
  const res = await pool.query<KatalogAlat>("SELECT * FROM fn_katalog_alat($1)", [
    kategoriId ?? null,
  ]);
  return res.rows;
}

export async function findAlatById(id: number): Promise<KatalogAlat | null> {
  const res = await pool.query<KatalogAlat>("SELECT * FROM fn_detail_alat($1)", [id]);
  return res.rows[0] ?? null;
}

export async function findDaftarAlat(kategoriId?: number): Promise<DaftarAlat[]> {
  const res = await pool.query<DaftarAlat>("SELECT * FROM fn_daftar_alat($1)", [
    kategoriId ?? null,
  ]);
  return res.rows;
}

export async function insertAlat(data: AlatDto): Promise<number> {
  const res = await pool.query<{ p_id: number }>(
    `CALL sp_tambah_alat(${sqlInt(data.kategori_id ?? null)}, ${sqlString(data.nama_alat.trim())}, ${sqlString(data.deskripsi || null)}, ${sqlDecimal(data.harga)}, NULL)`
  );
  const id = (res.rows[0] as ({ p_id: number } | undefined))?.p_id;
  if (id === undefined || id === null) {
    throw new Error("Tambah alat musik gagal: database tidak mengembalikan id");
  }
  return id;
}

export async function updateAlatById(id: number, data: AlatDto): Promise<boolean> {
  try {
    await pool.query(
      `CALL sp_ubah_alat(${sqlInt(id)}, ${sqlInt(data.kategori_id ?? null)}, ${sqlString(data.nama_alat.trim())}, ${sqlString(data.deskripsi || null)}, ${sqlDecimal(data.harga)})`
    );
    return true;
  } catch (err: unknown) {
    if (typeof err === "object" && err !== null && "code" in err && err.code === "TM404") {
      return false;
    }
    throw err;
  }
}

export async function deleteAlatById(id: number): Promise<boolean> {
  try {
    await pool.query(`CALL sp_hapus_alat(${sqlInt(id)})`);
    return true;
  } catch (err: unknown) {
    if (typeof err === "object" && err !== null && "code" in err && err.code === "TM404") {
      return false;
    }
    throw err;
  }
}
