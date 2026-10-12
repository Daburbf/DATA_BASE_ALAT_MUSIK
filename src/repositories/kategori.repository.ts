import { pool } from "@config/db";
import type { DaftarKategori, Kategori, KategoriDto } from "@models/kategori.model";
import { sqlInt, sqlString } from "@utils/sql-literal";

export async function findAllKategori(): Promise<Kategori[]> {
  const res = await pool.query<Kategori>("SELECT * FROM fn_daftar_kategori()");
  return res.rows;
}

export async function findDaftarKategori(): Promise<DaftarKategori[]> {
  const res = await pool.query<DaftarKategori>("SELECT * FROM fn_daftar_kategori_agregat()");
  return res.rows;
}

export async function insertKategori(data: KategoriDto): Promise<Kategori> {
  const res = await pool.query<{ p_id: number }>(
    `CALL sp_tambah_kategori(${sqlString(data.nama_kategori.trim())}, ${sqlString(data.deskripsi || null)}, NULL)`
  );
  const id = (res.rows[0] as ({ p_id: number } | undefined))?.p_id;
  if (id === undefined || id === null) {
    throw new Error("Tambah kategori gagal: database tidak mengembalikan id");
  }
  const detail = await pool.query<Kategori>("SELECT * FROM fn_daftar_kategori()");
  const row = detail.rows.find((k) => k.id === id);
  if (!row) throw new Error("Tambah kategori gagal: data tidak ditemukan setelah insert");
  return row;
}

export async function updateKategoriById(id: number, data: KategoriDto): Promise<Kategori | null> {
  try {
    await pool.query(
      `CALL sp_ubah_kategori(${sqlInt(id)}, ${sqlString(data.nama_kategori.trim())}, ${sqlString(data.deskripsi || null)})`
    );
  } catch (err: unknown) {
    if (typeof err === "object" && err !== null && "code" in err && err.code === "TM404") {
      return null;
    }
    throw err;
  }
  const detail = await pool.query<Kategori>("SELECT * FROM fn_daftar_kategori()");
  return detail.rows.find((k) => k.id === id) ?? null;
}

export async function deleteKategoriById(id: number): Promise<boolean> {
  try {
    await pool.query(`CALL sp_hapus_kategori(${sqlInt(id)})`);
    return true;
  } catch (err: unknown) {
    if (typeof err === "object" && err !== null && "code" in err && err.code === "TM404") {
      return false;
    }
    throw err;
  }
}
