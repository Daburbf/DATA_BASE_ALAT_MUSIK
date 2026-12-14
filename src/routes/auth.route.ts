/**
 * FILE: src/routes/auth.route.ts
 * TUJUAN: Route autentikasi: register, login, profile, logout, dan daftar sesi (admin).
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import { getProfile, listSessions, login, logout, register } from "@controllers/auth.controller";
import { authenticate } from "@middlewares/auth.middleware";
import { authorize } from "@middlewares/rbac.middleware";
import { Router } from "express";

const router = Router();

router.post("/register", register);
router.post("/login", login);

// Protected endpoints
router.get("/profile", authenticate, getProfile);
router.post("/logout", authenticate, logout);
router.get("/sessions", authenticate, authorize("admin"), listSessions);

export default router;

// [TANDA TAMBAH ROUTE AUTH] Tambahkan endpoint auth baru di atas baris ini, lalu buat handler-nya di auth.controller.ts.
