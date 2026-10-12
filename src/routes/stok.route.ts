import { Router } from "express";
import {
  getRingkasanStok,
  getStok,
  kurangiStok,
  tambahStok,
  tambahStokBatch,
  ubahStok,
} from "@controllers/stok.controller";
import { authenticate, requireRole } from "@middlewares/auth.middleware";

const router = Router();
router.use(authenticate, requireRole("admin"));

router.get("/", getStok);
router.get("/ringkasan", getRingkasanStok);
router.post("/", tambahStok);
router.post("/kurangi", kurangiStok);
router.post("/batch", tambahStokBatch);
router.put("/:id", ubahStok);

export default router;
