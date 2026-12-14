/**
 * FILE: src/services/reports.service.ts
 * TUJUAN: Logika laporan: meneruskan permintaan ringkasan pendapatan ke repository.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import * as ReportsRepository from "@repositories/reports.repository";
import type { MonthlyRevenueSummary } from "@models/reports.model";

export async function getMonthlyRevenueSummary(): Promise<MonthlyRevenueSummary[]> {
	return await ReportsRepository.getMonthlyRevenueSummary();
}

// [TANDA TAMBAH SERVICE REPORT] Tambahkan logika laporan baru di atas baris ini.
