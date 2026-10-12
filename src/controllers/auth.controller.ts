import type { Request, Response } from "express";
import * as authService from "@services/auth.service";
import { handleError, isNonEmptyString, parseId } from "@utils/http";

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export async function register(req: Request, res: Response): Promise<Response> {
  try {
    const { nama, email, password, telepon, alamat } = req.body ?? {};

    if (!isNonEmptyString(nama, 100)) {
      return res.status(400).json({ success: false, message: "Nama wajib diisi (maksimal 100 karakter)" });
    }
    if (!isNonEmptyString(email, 255) || !emailPattern.test(email.trim())) {
      return res.status(400).json({ success: false, message: "Format email tidak valid" });
    }
    if (typeof password !== "string" || password.length < 8 || password.length > 72) {
      return res.status(400).json({ success: false, message: "Password wajib 8 sampai 72 karakter" });
    }
    if (telepon !== undefined && (typeof telepon !== "string" || telepon.length > 20)) {
      return res.status(400).json({ success: false, message: "Nomor telepon maksimal 20 karakter" });
    }
    if (alamat !== undefined && typeof alamat !== "string") {
      return res.status(400).json({ success: false, message: "Alamat harus berupa teks" });
    }

    const pelangganId = await authService.registerPelanggan({ nama, email, password, telepon, alamat });
    return res.status(201).json({
      success: true,
      message: "Registrasi berhasil",
      data: { id: pelangganId },
    });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function login(req: Request, res: Response): Promise<Response> {
  try {
    const { email, password } = req.body ?? {};

    if (!isNonEmptyString(email, 255) || typeof password !== "string" || password === "") {
      return res.status(400).json({ success: false, message: "Email dan password wajib diisi" });
    }

    const result = await authService.login({ email, password });
    return res.status(200).json({ success: true, message: "Login berhasil", data: result });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function updateProfilSendiri(req: Request, res: Response): Promise<Response> {
  try {
    const { nama, email, telepon, alamat } = req.body ?? {};

    if (!isNonEmptyString(nama, 100)) {
      return res.status(400).json({ success: false, message: "Nama wajib diisi (maksimal 100 karakter)" });
    }
    if (!isNonEmptyString(email, 255) || !emailPattern.test(email.trim())) {
      return res.status(400).json({ success: false, message: "Format email tidak valid" });
    }
    if (telepon !== undefined && (typeof telepon !== "string" || telepon.length > 20)) {
      return res.status(400).json({ success: false, message: "Nomor telepon maksimal 20 karakter" });
    }
    if (alamat !== undefined && typeof alamat !== "string") {
      return res.status(400).json({ success: false, message: "Alamat harus berupa teks" });
    }

    await authService.updatePelanggan(req.user!.id, { nama, email, telepon, alamat }, req.user!.id, req.user!.role);
    return res.status(200).json({ success: true, message: "Profil berhasil diubah" });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function updatePelanggan(req: Request, res: Response): Promise<Response> {
  try {
    const id = parseId(req.params.id);
    const { nama, email, telepon, alamat } = req.body ?? {};

    if (id === null) {
      return res.status(400).json({ success: false, message: "ID pelanggan tidak valid" });
    }
    if (!isNonEmptyString(nama, 100)) {
      return res.status(400).json({ success: false, message: "Nama wajib diisi (maksimal 100 karakter)" });
    }
    if (!isNonEmptyString(email, 255) || !emailPattern.test(email.trim())) {
      return res.status(400).json({ success: false, message: "Format email tidak valid" });
    }

    await authService.updatePelanggan(id, { nama, email, telepon, alamat }, req.user!.id, req.user!.role);
    return res.status(200).json({ success: true, message: "Profil pelanggan berhasil diubah" });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function createAdmin(req: Request, res: Response): Promise<Response> {
  try {
    const { nama, email, password } = req.body ?? {};

    if (!isNonEmptyString(nama, 100)) {
      return res.status(400).json({ success: false, message: "Nama wajib diisi (maksimal 100 karakter)" });
    }
    if (!isNonEmptyString(email, 255) || !emailPattern.test(email.trim())) {
      return res.status(400).json({ success: false, message: "Format email tidak valid" });
    }
    if (typeof password !== "string" || password.length < 8 || password.length > 72) {
      return res.status(400).json({ success: false, message: "Password wajib 8 sampai 72 karakter" });
    }

    const id = await authService.createAdmin({ nama, email, password });
    return res.status(201).json({ success: true, message: "Admin berhasil ditambahkan", data: { id } });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function updateAdmin(req: Request, res: Response): Promise<Response> {
  try {
    const id = parseId(req.params.id);
    const { nama, email } = req.body ?? {};

    if (id === null) {
      return res.status(400).json({ success: false, message: "ID admin tidak valid" });
    }
    if (!isNonEmptyString(nama, 100)) {
      return res.status(400).json({ success: false, message: "Nama wajib diisi (maksimal 100 karakter)" });
    }
    if (!isNonEmptyString(email, 255) || !emailPattern.test(email.trim())) {
      return res.status(400).json({ success: false, message: "Format email tidak valid" });
    }

    await authService.updateAdmin(id, { nama, email });
    return res.status(200).json({ success: true, message: "Admin berhasil diubah" });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function deleteAdmin(req: Request, res: Response): Promise<Response> {
  try {
    const id = parseId(req.params.id);

    if (id === null) {
      return res.status(400).json({ success: false, message: "ID admin tidak valid" });
    }

    await authService.deleteAdmin(id);
    return res.status(200).json({ success: true, message: "Admin berhasil dihapus" });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function deleteAkunSendiri(req: Request, res: Response): Promise<Response> {
  try {
    await authService.deletePelanggan(req.user!.id, req.user!.id, req.user!.role);
    return res.status(200).json({ success: true, message: "Akun berhasil dihapus" });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function deletePelanggan(req: Request, res: Response): Promise<Response> {
  try {
    const id = parseId(req.params.id);

    if (id === null) {
      return res.status(400).json({ success: false, message: "ID pelanggan tidak valid" });
    }

    await authService.deletePelanggan(id, req.user!.id, req.user!.role);
    return res.status(200).json({ success: true, message: "Akun pelanggan berhasil dihapus" });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function getDaftarAdmin(_req: Request, res: Response): Promise<Response> {
  try {
    const data = await authService.getDaftarAdmin();
    return res.status(200).json({ success: true, data });
  } catch (err) {
    return handleError(res, err);
  }
}

export async function getDaftarPelanggan(_req: Request, res: Response): Promise<Response> {
  try {
    const data = await authService.getDaftarPelanggan();
    return res.status(200).json({ success: true, data });
  } catch (err) {
    return handleError(res, err);
  }
}
