// Endpoint laporan penjualan, khusus admin.

import { revenueReport } from "@controllers/reports.controller";
import { authenticate } from "@middlewares/auth.middleware";
import { authorize } from "@middlewares/rbac.middleware";
import { Router } from "express";

const router = Router();

router.get("/revenue", authenticate, authorize("admin"), revenueReport);

export default router;

// Mau tambah laporan baru? Taruh di sini.
