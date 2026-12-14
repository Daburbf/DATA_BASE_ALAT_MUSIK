// Query laporan: baca view ringkasan pendapatan bulanan.

import type { MonthlyRevenueSummary } from "@models/reports.model";
import { sql } from "../database/db";

export async function getMonthlyRevenueSummary(): Promise<MonthlyRevenueSummary[]> {
	const rows = await sql<MonthlyRevenueSummary[]>`SELECT * FROM vw_monthly_revenue_summary`;

	return rows.map((row) => ({
		year: Number(row.year),
		month: Number(row.month),
		total_orders: Number(row.total_orders),
		unique_customers: Number(row.unique_customers),
		total_items_sold: Number(row.total_items_sold),
		total_revenue: Number(row.total_revenue),
		avg_order_value: Number(row.avg_order_value),
	}));
}

// Mau tambah query laporan? Taruh di sini.
