/**
 * FILE: src/services/auth.service.ts
 * TUJUAN: Logika auth: register, login, pembuatan JWT, sesi, dan logout.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type { LoginDto, LoginResponse, RegisterDto } from "@models/auth.model";
import { UnauthorizedError } from "@app-types/app-error";
import * as AuthRepository from "@repositories/auth.repository";
import type { Request } from "express";
import { SignJWT } from "jose";

const secret = new TextEncoder().encode(process.env.JWT_SECRET!);

export async function generateToken(
	userId: number,
	email: string,
	role: string,
): Promise<string> {
	return await new SignJWT({ userId, email, role })
		.setProtectedHeader({ alg: "HS256" })
		.setJti(crypto.randomUUID())
		.setIssuedAt()
		.setExpirationTime("7d")
		.sign(secret);
}

export interface RegisteredUser {
	id: number;
	name: string;
	email: string;
	role: "customer";
}

export async function registerUser(data: RegisterDto): Promise<RegisteredUser> {
	const name = data.name?.trim() || data.email.split("@")[0]!;
	const hashedPassword = await Bun.password.hash(data.password, {
		algorithm: "bcrypt",
		cost: 4,
	});

	const userId = await AuthRepository.createUser(name, data.email, hashedPassword);

	return {
		id: userId,
		name,
		email: data.email,
		role: "customer",
	};
}

export async function loginUser(data: LoginDto): Promise<LoginResponse> {
	const user = await AuthRepository.findUserByEmail(data.email);

	if (!user) {
		throw new UnauthorizedError("Invalid email or password");
	}

	const isValid = await Bun.password.verify(data.password, user.password);

	if (!isValid) {
		throw new UnauthorizedError("Invalid email or password");
	}

	const { password: _, ...publicUser } = user;
	const token = await generateToken(user.id, user.email, user.role);
	const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);

	await AuthRepository.createUserSession(user.id, token, expiresAt);

	return { user: publicUser, token };
}

export async function logoutUser(token?: string): Promise<void> {
	if (!token) {
		throw new UnauthorizedError("Unauthorized: Missing token");
	}

	await AuthRepository.logoutUserSession(token);
}

export async function getAllSessions() {
	return await AuthRepository.findAllSessions();
}

export function getAuthUser(req: Request) {
	if (!req.user) {
		throw new UnauthorizedError("Unauthorized: User is not authenticated");
	}

	return req.user;
}

// [TANDA TAMBAH SERVICE AUTH] Tambahkan logika auth baru di atas baris ini.
