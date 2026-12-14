// Endpoint auth: register, login, profile, logout, dan daftar sesi admin.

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

// Mau tambah endpoint auth? Taruh di sini, lalu buat handler-nya di controller.
