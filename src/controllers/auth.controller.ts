// Handler auth: validasi input, panggil service, lalu kirim response.

import { loginSchema, registerSchema } from "@models/auth.model";
import { getAllSessions, getAuthUser, loginUser, logoutUser, registerUser } from "@services/auth.service";
import { AppError, ValidationError } from "@app-types/app-error";
import { findActiveSessionByToken } from "@repositories/auth.repository";
import { asyncHandler } from "@lib/async-handler";
import type { Request, Response } from "express";

export const register = asyncHandler(async (req: Request, res: Response) => {
   const result = registerSchema.safeParse(req.body);

   if (!result.success) {
      throw new ValidationError("Validation failed");
   }

   const user = await registerUser(result.data);

   res.status(201).json({
      success: true,
      message: "Register success",
      data: user,
   });
});

export const login = asyncHandler(async (req: Request, res: Response) => {
   const token = req.headers.authorization?.match(/^Bearer (.+)$/i)?.[1];
   if (token && await findActiveSessionByToken(token)) {
      throw new AppError("Logout terlebih dahulu sebelum masuk ke akun lain", 409);
   }

   const result = loginSchema.safeParse(req.body);

   if (!result.success) {
      throw new ValidationError("Validation failed");
   }

   const data = await loginUser(result.data);

   res.status(200).json({
      success: true,
      message: "Login success",
      data,
   });
});

export const getProfile = asyncHandler(async (req: Request, res: Response) => {
   const user = getAuthUser(req);

   res.status(200).json({
      success: true,
      message: "Get profile success",
      data: user,
   });
});

export const logout = asyncHandler(async (req: Request, res: Response) => {
   await logoutUser(req.token);

   res.status(200).json({
      success: true,
      message: "Logout success",
   });
});

export const listSessions = asyncHandler(async (_req: Request, res: Response) => {
   const sessions = await getAllSessions();

   res.status(200).json({
      success: true,
      message: "Get user sessions success",
      data: sessions,
   });
});

// Mau tambah handler auth? Taruh di sini.
