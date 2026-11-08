import * as ReportsRepository from "@repositories/reports.repository";
import type { MonthlyRevenueSummary, TopSellingAlatMusikReport } from "@models/reports.model";

export async function getMonthlyRevenueSummary(): Promise<MonthlyRevenueSummary[]> {
	return await ReportsRepository.getMonthlyRevenueSummary();
}

export async function getTopSellingAlatMusikReport(): Promise<TopSellingAlatMusikReport[]> {
	return await ReportsRepository.getTopSellingAlatMusik();
}
