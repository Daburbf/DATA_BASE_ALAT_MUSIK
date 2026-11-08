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

export const topSellingAlatMusikReportSchema = z.object({
	alat_id: z.number(),
	name: z.string(),
	category: z.string(),
	brand: z.string(),
	price: z.coerce.number(),
	remaining_stock: z.coerce.number(),
	total_sold: z.coerce.number(),
	total_revenue: z.coerce.number(),
});

export type MonthlyRevenueSummary = z.infer<typeof monthlyRevenueSummarySchema>;
export type TopSellingAlatMusikReport = z.infer<typeof topSellingAlatMusikReportSchema>;
