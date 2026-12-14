// Tambahan tipe Request: user yang login dan token aktif.

export interface AuthUserPayload {
	userId: number;
	name: string | null;
	email: string;
	role: string;
}

declare global {
	namespace Express {
		interface Request {
			user?: AuthUserPayload;
			token?: string;
		}
	}
}
