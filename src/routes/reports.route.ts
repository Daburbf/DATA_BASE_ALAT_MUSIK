/**
 * FILE: src/routes/reports.route.ts
 * TUJUAN: Route laporan penjualan; hanya untuk admin.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { revenueReport } from "@controllers/reports.controller";
import { authenticate } from "@middlewares/auth.middleware";
import { authorize } from "@middlewares/rbac.middleware";
import { Router } from "express";

const router = Router();

router.get("/revenue", authenticate, authorize("admin"), revenueReport);

export default router;

// [TANDA TAMBAH ROUTE REPORT] Tambahkan endpoint laporan baru di atas baris ini.
