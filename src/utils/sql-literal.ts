// Bantuan kecil untuk panggil procedure yang pakai COMMIT manual.
// pg gagal commit kalau query masih pakai $1/$2, jadi CALL dirakit
// sebagai teks biasa lewat fungsi di bawah. Semua nilai wajib lewat sini
// supaya petik satu di-escape dan tidak bisa nyelip SQL dari input user.

export function sqlInt(value: number | null | undefined): string {
  if (value === null || value === undefined) return "NULL";
  if (!Number.isInteger(value)) throw new Error(`Nilai integer tidak valid: ${value}`);
  return String(value);
}

export function sqlDecimal(value: number | null | undefined): string {
  if (value === null || value === undefined) return "NULL";
  if (typeof value !== "number" || !Number.isFinite(value)) {
    throw new Error(`Nilai desimal tidak valid: ${value}`);
  }
  return String(value);
}

export function sqlString(value: string | null | undefined): string {
  if (value === null || value === undefined) return "NULL";
  return `'${value.replace(/'/g, "''")}'`;
}

export function sqlJsonb(value: unknown): string {
  if (value === null || value === undefined) return "NULL::jsonb";
  const json = JSON.stringify(value).replace(/'/g, "''");
  return `'${json}'::jsonb`;
}
