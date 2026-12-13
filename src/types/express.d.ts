export interface AuthUserPayload {
	userId: number;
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
