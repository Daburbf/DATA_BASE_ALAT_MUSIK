// Query auth: function/procedure user dan sesi login.

import type { User } from "@models/users.model";
import { authSql, adminSql } from "../database/pools";

export async function findUserByEmail(email: string): Promise<User | null> {
	const [user] = await authSql<User[]>`SELECT * FROM get_user_with_password_by_email(${email})`;
	return user ?? null;
}

export interface UserSession {
	id: number;
	user_id: number;
	name: string | null;
	email: string;
	role: string;
	token: string;
	is_active: boolean;
	login_at: Date;
	logout_at: Date | null;
	expires_at: Date;
}

export interface UserSessionView {
	session_id: number;
	user_id: number;
	name: string | null;
	email: string;
	role: string;
	is_active: boolean;
	status: string;
	login_at: Date;
	logout_at: Date | null;
	expires_at: Date;
}

export async function createUser(
	name: string,
	email: string,
	hashedPassword: string,
): Promise<number> {
	const [result] = await authSql<{ p_user_id: number }[]>`
		CALL register_user(${name}, ${email}, ${hashedPassword}, NULL)
	`;
	return result!.p_user_id;
}

export async function createUserSession(
	userId: number,
	token: string,
	expiresAt: Date,
): Promise<void> {
	await authSql`CALL create_user_session(${userId}, ${token}, ${expiresAt.toISOString()}::TIMESTAMP)`;
}

export async function logoutUserSession(token: string): Promise<void> {
	await authSql`CALL logout_user_session(${token})`;
}

export async function findActiveSessionByToken(token: string): Promise<UserSession | null> {
	const [session] = await authSql<UserSession[]>`SELECT * FROM get_active_session_by_token(${token})`;
	return session ?? null;
}

export async function findAllSessions(): Promise<UserSessionView[]> {
	return await adminSql<UserSessionView[]>`SELECT * FROM list_user_sessions()`;
}
