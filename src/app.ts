/**
 * FILE: src/app.ts
 * TUJUAN: Entry point Express: middleware global, router /api/v1, handler 404, dan error handler.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type { Request, Response } from "express";
import express from "express";
import { errorHandler, notFoundHandler } from "@middlewares/error.middleware";
import routes from "./routes";

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use("/api/v1", routes);

app.get("/", (req: Request, res: Response) => {
	try {
		res.status(200).json({
			success: true,
			message: "REST API Toko Alat Musik is running",
			endpoints: "/api/v1",
		});
	} catch (error) {
		res.status(500).json({ message: "Internal Server Error" });
	}
});

app.use(notFoundHandler);
app.use(errorHandler);

app.listen(PORT, () => {
	console.log(`Server is running on http://localhost:${PORT}`);
});

export default app;

// [TANDA TAMBAH GLOBAL] Pasang middleware/router global baru di atas baris ini.
