// Handler laporan: kirim ringkasan pendapatan bulanan.

import { asyncHandler } from "@lib/async-handler";
import { getMonthlyRevenueSummary } from "@services/reports.service";
import type { Request, Response } from "express";

export const revenueReport = asyncHandler(async (req: Request, res: Response) => {
   const data = await getMonthlyRevenueSummary();

   res.status(200).json({
      success: true,
      message: "Get monthly revenue summary success",
      data,
   });
});

// Mau tambah handler laporan? Taruh di sini.
