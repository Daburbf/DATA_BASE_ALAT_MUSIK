/**
 * FILE: src/types/express.d.ts
 * TUJUAN: Tipe tambahan Request Express: user terautentikasi dan token aktif.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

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
