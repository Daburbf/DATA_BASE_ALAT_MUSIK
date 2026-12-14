/**
 * FILE: src/controllers/reports.controller.ts
 * TUJUAN: Controller laporan: mengembalikan ringkasan pendapatan bulanan.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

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

// [TANDA TAMBAH CONTROLLER REPORT] Tambahkan handler laporan baru di atas baris ini.
