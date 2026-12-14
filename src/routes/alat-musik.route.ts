/**
 * FILE: src/routes/alat-musik.route.ts
 * TUJUAN: Route katalog alat musik; endpoint tulis dibatasi role admin.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { create, destroy, index, show, update } from "@controllers/alat-musik.controller";
import { authenticate } from "@middlewares/auth.middleware";
import { authorize } from "@middlewares/rbac.middleware";
import { Router } from "express";

const router = Router();

router.get("/", index);
router.get("/:id", show);

// admin-only endpoints
router.post("/", authenticate, authorize("admin"), create);
router.put("/:id", authenticate, authorize("admin"), update);
router.delete("/:id", authenticate, authorize("admin"), destroy);

export default router;

// [TANDA TAMBAH ROUTE ALAT MUSIK] Tambahkan endpoint alat musik baru di atas baris ini.
