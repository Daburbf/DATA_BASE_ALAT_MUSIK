import { Router } from "express";
import {
  createAdmin,
  deleteAdmin,
  deleteAkunSendiri,
  deletePelanggan,
  getDaftarAdmin,
  getDaftarPelanggan,
  login,
  register,
  updateAdmin,
  updatePelanggan,
  updateProfilSendiri,
} from "@controllers/auth.controller";
import { authenticate, requireRole } from "@middlewares/auth.middleware";

const router = Router();
router.post("/register", register);
router.post("/login", login);
router.put("/me", authenticate, updateProfilSendiri);
router.delete("/me", authenticate, requireRole("pelanggan"), deleteAkunSendiri);
router.put("/pelanggan/:id", authenticate, requireRole("admin"), updatePelanggan);
router.delete("/pelanggan/:id", authenticate, requireRole("admin"), deletePelanggan);
router.get("/admin", authenticate, requireRole("admin"), getDaftarAdmin);
router.post("/admin", authenticate, requireRole("admin"), createAdmin);
router.put("/admin/:id", authenticate, requireRole("admin"), updateAdmin);
router.delete("/admin/:id", authenticate, requireRole("admin"), deleteAdmin);
router.get("/pelanggan", authenticate, requireRole("admin"), getDaftarPelanggan);

export default router;
