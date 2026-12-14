// Endpoint katalog alat musik; create, update, dan delete khusus admin.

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

// Mau tambah endpoint alat musik? Taruh di sini.
