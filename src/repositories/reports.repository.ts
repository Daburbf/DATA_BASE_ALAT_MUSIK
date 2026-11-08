import type { MonthlyRevenueSummary, TopSellingAlatMusikReport } from "@models/reports.model";
import { sql } from "../database/db";

export async function getMonthlyRevenueSummary(): Promise<MonthlyRevenueSummary[]> {
	return await sql<MonthlyRevenueSummary[]>`SELECT * FROM vw_monthly_revenue_summary`;
}

export async function getTopSellingAlatMusik(): Promise<TopSellingAlatMusikReport[]> {
	return await sql<TopSellingAlatMusikReport[]>`SELECT * FROM vw_top_selling_alat_musik`;
}
