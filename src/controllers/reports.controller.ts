import { asyncHandler } from "@lib/async-handler";
import { getMonthlyRevenueSummary, getTopSellingAlatMusikReport } from "@services/reports.service";
import type { Request, Response } from "express";

export const revenueReport = asyncHandler(async (req: Request, res: Response) => {
   const data = await getMonthlyRevenueSummary();

   res.status(200).json({
      success: true,
      message: "Get monthly revenue summary success",
      data,
   });
});

export const topSellingAlatMusik = asyncHandler(async (req: Request, res: Response) => {
   const data = await getTopSellingAlatMusikReport();

   res.status(200).json({
      success: true,
      message: "Get top selling alat musik success",
      data,
   });
});
