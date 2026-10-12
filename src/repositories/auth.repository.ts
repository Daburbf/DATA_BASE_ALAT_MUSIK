import { pool } from "@config/db";
import type { AkunLogin, DaftarAdmin, DaftarPelanggan } from "@models/auth.model";
import { sqlInt, sqlString } from "@utils/sql-literal";

interface CreatePelangganData {
  nama: string;
  email: string;
  passwordHash: string;
  telepon?: string;
  alamat?: string;
}

export async function findAkunByEmail(email: string): Promise<AkunLogin | null> {
  const res = await pool.query<AkunLogin>("SELECT * FROM fn_ambil_akun_login($1)", [email]);
  return res.rows[0] ?? null;
}

export async function findDaftarAdmin(): Promise<DaftarAdmin[]> {
  const res = await pool.query<DaftarAdmin>("SELECT * FROM fn_daftar_admin()");
  return res.rows;
}

export async function findDaftarPelanggan(): Promise<DaftarPelanggan[]> {
  const res = await pool.query<DaftarPelanggan>("SELECT * FROM fn_daftar_pelanggan()");
  return res.rows;
}

export async function updatePelanggan(
  id: number,
  data: { nama: string; email: string; telepon?: string; alamat?: string },
  akunId: number,
  role: string
): Promise<void> {
  await pool.query(
    `CALL sp_ubah_pelanggan(${sqlInt(id)}, ${sqlString(data.nama)}, ${sqlString(data.email)}, ${sqlString(data.telepon || null)}, ${sqlString(data.alamat || null)}, ${sqlInt(akunId)}, ${sqlString(role)})`
  );
}

export async function createAdmin(data: { nama: string; email: string; passwordHash: string }): Promise<number> {
  const res = await pool.query<{ p_id: number }>(
    `CALL sp_tambah_admin(${sqlString(data.nama)}, ${sqlString(data.email)}, ${sqlString(data.passwordHash)}, NULL)`
  );
  const id = (res.rows[0] as ({ p_id: number } | undefined))?.p_id;
  if (id === undefined || id === null) {
    throw new Error("Tambah admin gagal: database tidak mengembalikan id");
  }
  return id;
}

export async function updateAdmin(id: number, data: { nama: string; email: string }): Promise<void> {
  await pool.query(
    `CALL sp_ubah_admin(${sqlInt(id)}, ${sqlString(data.nama)}, ${sqlString(data.email)})`
  );
}

export async function deleteAdmin(id: number): Promise<void> {
  await pool.query(`CALL sp_hapus_admin(${sqlInt(id)})`);
}

export async function deletePelanggan(pelangganId: number, akunId: number, role: string): Promise<void> {
  await pool.query(
    `CALL sp_hapus_pelanggan(${sqlInt(pelangganId)}, ${sqlInt(akunId)}, ${sqlString(role)})`
  );
}

export async function createPelanggan(data: CreatePelangganData): Promise<number> {
  const res = await pool.query<{ p_pelanggan_id: number }>(
    `CALL sp_registrasi_pelanggan(${sqlString(data.nama)}, ${sqlString(data.email)}, ${sqlString(data.passwordHash)}, ${sqlString(data.telepon || null)}, ${sqlString(data.alamat || null)}, NULL)`
  );

  const pelangganId = (res.rows[0] as ({ p_pelanggan_id: number } | undefined))?.p_pelanggan_id;
  if (pelangganId === undefined || pelangganId === null) {
    throw new Error("Registrasi pelanggan gagal: database tidak mengembalikan id");
  }

  return pelangganId;
}
