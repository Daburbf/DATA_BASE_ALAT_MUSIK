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

// Aliases untuk kompatibilitas
router.use("/books", alatMusik);
router.use("/pembelian", orders);
router.use("/laporan", reports);

export default router;
