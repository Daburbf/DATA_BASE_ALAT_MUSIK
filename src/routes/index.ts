// Daftar router utama untuk /api/v1.

import { Router } from "express";
import auth from "./auth.route";
import alatMusik from "./alat-musik.route";
import orders from "./orders.route";
import reports from "./reports.route";

const router = Router();

router.use("/auth", auth);
router.use("/alat-musik", alatMusik);
router.use("/orders", orders);
router.use("/reports", reports);

export default router;

// Mau daftar modul baru? Tambahkan router-nya di sini.
