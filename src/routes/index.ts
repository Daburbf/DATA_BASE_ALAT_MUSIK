/**
 * FILE: src/routes/index.ts
 * TUJUAN: Router utama /api/v1 yang menggabungkan router tiap modul.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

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

// [TANDA TAMBAH MODUL] Daftarkan router modul baru di atas baris ini.
