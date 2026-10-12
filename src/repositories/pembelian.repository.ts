import { pool } from "@config/db";
import type {
  CheckoutItemDto,
  CheckoutResult,
  DaftarPembelian,
  DetailPembelian,
  RiwayatPembelian,
  StatusPembelian,
} from "@models/pembelian.model";
import type { Role } from "@models/auth.model";
import { sqlInt, sqlJsonb, sqlString } from "@utils/sql-literal";

export async function createCheckout(
  pelangganId: number,
  items: CheckoutItemDto[]
): Promise<CheckoutResult> {
  const res = await pool.query<{ p_pembelian_id: number; p_total: number }>(
    `CALL sp_checkout_pembelian(${sqlInt(pelangganId)}, ${sqlJsonb(items)}, NULL, NULL)`
  );

  const row = res.rows[0] as ({ p_pembelian_id: number; p_total: number } | undefined);
  if (!row || row.p_pembelian_id === null || row.p_pembelian_id === undefined) {
    throw new Error("Checkout gagal: database tidak mengembalikan hasil");
  }
  return { pembelian_id: row.p_pembelian_id, total: row.p_total };
}

export async function findRiwayatByPelanggan(pelangganId: number): Promise<RiwayatPembelian[]> {
  const res = await pool.query<RiwayatPembelian>("SELECT * FROM fn_riwayat_pembelian($1)", [
    pelangganId,
  ]);
  return res.rows;
}

export async function findRiwayatSemua(): Promise<RiwayatPembelian[]> {
  const res = await pool.query<RiwayatPembelian>("SELECT * FROM fn_riwayat_pembelian(NULL)");
  return res.rows;
}

export async function findDaftarPembelian(pelangganId?: number): Promise<DaftarPembelian[]> {
  const res = await pool.query<DaftarPembelian>("SELECT * FROM fn_daftar_pembelian($1)", [
    pelangganId ?? null,
  ]);
  return res.rows;
}

export async function findDetailPembelian(
  pembelianId?: number,
  pelangganId?: number
): Promise<DetailPembelian[]> {
  const res = await pool.query<DetailPembelian>("SELECT * FROM fn_detail_pembelian($1, $2)", [
    pembelianId ?? null,
    pelangganId ?? null,
  ]);
  return res.rows;
}

export async function ubahStatusPembelian(
  pembelianId: number,
  status: StatusPembelian,
  akunId: number,
  role: Role
): Promise<void> {
  await pool.query(
    `CALL sp_ubah_status_pembelian(${sqlInt(pembelianId)}, ${sqlString(status)}, ${sqlInt(akunId)}, ${sqlString(role)})`
  );
}

export async function hapusPembelian(
  pembelianId: number,
  akunId: number,
  role: Role
): Promise<void> {
  await pool.query(
    `CALL sp_hapus_pembelian(${sqlInt(pembelianId)}, ${sqlInt(akunId)}, ${sqlString(role)})`
  );
}
