// Schema dan tipe ringkasan pendapatan bulanan.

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

// Mau tambah schema laporan? Taruh di sini.
