// Logika laporan: ambil ringkasan pendapatan dari repository.

import * as ReportsRepository from "@repositories/reports.repository";
import type { MonthlyRevenueSummary } from "@models/reports.model";

export async function getMonthlyRevenueSummary(): Promise<MonthlyRevenueSummary[]> {
	return await ReportsRepository.getMonthlyRevenueSummary();
}

// Mau tambah logika laporan? Taruh di sini.
