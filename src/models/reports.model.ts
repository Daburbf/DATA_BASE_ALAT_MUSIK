/**
 * FILE: src/models/reports.model.ts
 * TUJUAN: Schema dan tipe untuk ringkasan pendapatan bulanan.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { z } from "zod";

export const monthlyRevenueSummarySchema = z.object({
	year: z.number(),
	month: z.number(),
	total_orders: z.coerce.number(),
	unique_customers: z.coerce.number(),
	total_items_sold: z.coerce.number(),
	total_revenue: z.coerce.number(),
	avg_order_value: z.coerce.number(),
});

export type MonthlyRevenueSummary = z.infer<typeof monthlyRevenueSummarySchema>;

// [TANDA TAMBAH MODEL REPORT] Tambahkan schema/tipe laporan baru di atas baris ini.
