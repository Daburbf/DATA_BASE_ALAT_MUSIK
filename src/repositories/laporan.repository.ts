import { pool } from "@config/db";
import { sqlInt, sqlString } from "@utils/sql-literal";
import type {
  AlatTerlaris,
  LaporanPenjualanBulanan,
  LogAktivitas,
  PendapatanPerKategori,
  PenjualanPerBulan,
} from "@models/laporan.model";

export async function findPenjualanBulanan(
  bulan: number,
  tahun: number
): Promise<LaporanPenjualanBulanan> {
  const res = await pool.query<LaporanPenjualanBulanan>(
    "SELECT * FROM fn_laporan_penjualan_bulanan($1, $2)",
    [bulan, tahun]
  );
  return res.rows[0]!;
}

export async function findAlatTerlaris(): Promise<AlatTerlaris[]> {
  const res = await pool.query<AlatTerlaris>("SELECT * FROM fn_daftar_alat_terlaris()");
  return res.rows;
}

export async function findLogAktivitas(): Promise<LogAktivitas[]> {
  const res = await pool.query<LogAktivitas>("SELECT * FROM fn_log_aktivitas_terbaru()");
  return res.rows;
}

export async function findPendapatanPerKategori(): Promise<PendapatanPerKategori[]> {
  const res = await pool.query<PendapatanPerKategori>("SELECT * FROM fn_pendapatan_per_kategori()");
  return res.rows;
}

export async function findPenjualanPerBulan(tahun?: number): Promise<PenjualanPerBulan[]> {
  const res = await pool.query<PenjualanPerBulan>("SELECT * FROM fn_penjualan_per_bulan($1)", [
    tahun ?? null,
  ]);
  return res.rows;
}

export async function tambahLog(sumber: string, keterangan: string): Promise<void> {
  
  await pool.query(
    `CALL sp_tambah_log_aktivitas(${sqlString(sumber)}, ${sqlString(keterangan)})`
  );
}

export async function hapusLogLama(hari: number): Promise<void> {
  
  await pool.query(`CALL sp_hapus_log_lama(${sqlInt(hari)})`);
}

export async function findSemuaLogAktivitas(
  sumber?: string,
  limit = 100
): Promise<LogAktivitas[]> {
  const batas = Number.isInteger(limit) && limit > 0 && limit <= 500 ? limit : 100;

  const res = await pool.query<LogAktivitas>("SELECT * FROM fn_daftar_log_aktivitas($1, $2)", [
    sumber ?? null,
    batas,
  ]);
  return res.rows;
}
