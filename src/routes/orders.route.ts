/**
 * FILE: src/routes/orders.route.ts
 * TUJUAN: Route pesanan: list/detail, checkout customer, dan pembatalan pesanan.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import {
   cancelOrderHandler,
   checkoutOrderHandler,
   index,
   show,
} from "@controllers/orders.controller";
import { authenticate } from "@middlewares/auth.middleware";
import { authorize } from "@middlewares/rbac.middleware";
import { Router } from "express";

const router = Router();

router.get("/", authenticate, index);
router.get("/:id", authenticate, show);
router.post("/", authenticate, authorize("customer"), checkoutOrderHandler);
router.delete("/:id", authenticate, cancelOrderHandler);

export default router;

// [TANDA TAMBAH ROUTE ORDER] Tambahkan endpoint order baru di atas baris ini.
