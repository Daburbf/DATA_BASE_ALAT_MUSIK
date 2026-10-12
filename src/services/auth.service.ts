import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";
import { jwtExpiresIn, jwtSecret } from "@config/jwt";
import type {
  DaftarAdmin,
  DaftarPelanggan,
  LoginDto,
  LoginResult,
  RegisterDto,
  Role,
} from "@models/auth.model";
import * as authRepo from "@repositories/auth.repository";
import { AppError } from "@utils/app-error";

export async function registerPelanggan(data: RegisterDto): Promise<number> {
  const passwordHash = await bcrypt.hash(data.password, 10);

  return await authRepo.createPelanggan({
    nama: data.nama,
    email: data.email,
    passwordHash,
    telepon: data.telepon,
    alamat: data.alamat,
  });
}

export async function login(data: LoginDto): Promise<LoginResult> {
  const akun = await authRepo.findAkunByEmail(data.email);
  const passwordCocok = akun ? await bcrypt.compare(data.password, akun.password) : false;

  if (!akun || !passwordCocok) {
    throw new AppError("Email atau password salah", 401);
  }

  const token = jwt.sign({ id: akun.akun_id, role: akun.role }, jwtSecret, {
    expiresIn: jwtExpiresIn,
  });

  return {
    token,
    akun: { id: akun.akun_id, nama: akun.nama, role: akun.role },
  };
}

export async function updatePelanggan(
  id: number,
  data: { nama: string; email: string; telepon?: string; alamat?: string },
  akunId: number,
  role: Role
): Promise<void> {
  await authRepo.updatePelanggan(id, data, akunId, role);
}

export async function createAdmin(data: RegisterDto): Promise<number> {
  const passwordHash = await bcrypt.hash(data.password, 10);

  return await authRepo.createAdmin({ nama: data.nama, email: data.email, passwordHash });
}

export async function updateAdmin(id: number, data: { nama: string; email: string }): Promise<void> {
  await authRepo.updateAdmin(id, data);
}

export async function deleteAdmin(id: number): Promise<void> {
  await authRepo.deleteAdmin(id);
}

export async function deletePelanggan(pelangganId: number, akunId: number, role: Role): Promise<void> {
  await authRepo.deletePelanggan(pelangganId, akunId, role);
}

export async function getDaftarAdmin(): Promise<DaftarAdmin[]> {
  return await authRepo.findDaftarAdmin();
}

export async function getDaftarPelanggan(): Promise<DaftarPelanggan[]> {
  return await authRepo.findDaftarPelanggan();
}
