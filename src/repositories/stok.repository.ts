import { pool } from "@config/db";
import type { RingkasanStok, StokAlat, TambahStokDto } from "@models/stok.model";
import { sqlInt, sqlJsonb } from "@utils/sql-literal";

export async function findAllStok(): Promise<StokAlat[]> {
  const res = await pool.query<StokAlat>("SELECT * FROM fn_daftar_stok()");
  return res.rows;
}

export async function findRingkasanStok(): Promise<RingkasanStok> {
  const res = await pool.query<RingkasanStok>("SELECT * FROM fn_ringkasan_stok()");
  const row = res.rows[0];
  if (!row) {
    return { total_alat: 0, total_unit: 0, stok_kosong: 0, stok_menipis: 0 };
  }
  return row;
}

export async function tambahStok(data: TambahStokDto, adminId: number): Promise<void> {
  await pool.query(`CALL sp_tambah_stok(${sqlInt(data.alat_id)}, ${sqlInt(data.jumlah)}, ${sqlInt(adminId)})`);
}

export async function kurangiStok(data: TambahStokDto, adminId: number): Promise<void> {
  await pool.query(`CALL sp_kurangi_stok(${sqlInt(data.alat_id)}, ${sqlInt(data.jumlah)}, ${sqlInt(adminId)})`);
}

export async function tambahStokBatch(items: TambahStokDto[], adminId: number): Promise<void> {
  await pool.query(`CALL sp_tambah_stok_batch(${sqlJsonb(items)}, ${sqlInt(adminId)})`);
}

export async function ubahStok(stokId: number, jumlah: number, adminId: number): Promise<void> {
  await pool.query(`CALL sp_ubah_stok(${sqlInt(stokId)}, ${sqlInt(jumlah)}, ${sqlInt(adminId)})`);
}
