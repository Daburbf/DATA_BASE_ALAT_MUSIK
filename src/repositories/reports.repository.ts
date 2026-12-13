import type { MonthlyRevenueSummary } from "@models/reports.model";
import { sql } from "../database/db";

export async function getMonthlyRevenueSummary(): Promise<MonthlyRevenueSummary[]> {
	return await sql<MonthlyRevenueSummary[]>`SELECT * FROM vw_monthly_revenue_summary`;
}
