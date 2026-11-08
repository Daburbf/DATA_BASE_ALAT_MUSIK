import { z } from "zod";

export const alatMusikSchema = z.object({
	id: z
		.number()
		.int()
		.positive(),

	name: z
		.string()
		.trim()
		.min(1, "Name cannot be empty")
		.max(255, "Name maximum length is 255 characters"),

	category: z
		.string()
		.trim()
		.min(1, "Category cannot be empty")
		.max(100, "Category maximum length is 100 characters"),

	brand: z
		.string()
		.trim()
		.min(1, "Brand cannot be empty")
		.max(100, "Brand maximum length is 100 characters"),

	price: z.coerce.number().min(0, "Price cannot be negative"),

	stock_quantity: z.coerce
		.number()
		.int()
		.min(0, "Stock quantity cannot be negative"),

	updated_at: z.date().optional(),
	created_at: z.date().optional(),
});

export const createAlatMusikSchema = z.preprocess((val: any) => {
	if (typeof val === "object" && val !== null) {
		return {
			name: val.name ?? val.nama_alat ?? val.nama,
			category: val.category ?? val.nama_kategori ?? val.kategori ?? "Umum",
			brand: val.brand ?? val.merk ?? "Standard",
			price: val.price ?? val.harga,
			stock_quantity: val.stock_quantity ?? val.stok ?? val.jumlah ?? 0,
		};
	}
	return val;
}, alatMusikSchema.omit({
	id: true,
	updated_at: true,
	created_at: true,
}));

export const updateAlatMusikSchema = z.preprocess((val: any) => {
	if (typeof val === "object" && val !== null) {
		const out: Record<string, any> = {};
		if (val.name !== undefined || val.nama_alat !== undefined || val.nama !== undefined) {
			out.name = val.name ?? val.nama_alat ?? val.nama;
		}
		if (val.category !== undefined || val.nama_kategori !== undefined || val.kategori !== undefined) {
			out.category = val.category ?? val.nama_kategori ?? val.kategori;
		}
		if (val.brand !== undefined || val.merk !== undefined) {
			out.brand = val.brand ?? val.merk;
		}
		if (val.price !== undefined || val.harga !== undefined) {
			out.price = val.price ?? val.harga;
		}
		if (val.stock_quantity !== undefined || val.stok !== undefined || val.jumlah !== undefined) {
			out.stock_quantity = val.stock_quantity ?? val.stok ?? val.jumlah;
		}
		return out;
	}
	return val;
}, alatMusikSchema
	.omit({ id: true, updated_at: true, created_at: true })
	.partial());

export const alatMusikIdParamSchema = z.object({
	id: z.coerce
		.number()
		.int()
		.positive("ID must be a positive integer"),
});

export type AlatMusik = z.infer<typeof alatMusikSchema>;
export type CreateAlatMusikDto = z.infer<typeof createAlatMusikSchema>;
export type UpdateAlatMusikDto = z.infer<typeof updateAlatMusikSchema>;
export type AlatMusikIdParams = z.infer<typeof alatMusikIdParamSchema>;
