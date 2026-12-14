import { connect } from "./db";

export const customerSql = connect("toko_customer", process.env.DB_CUSTOMER_PASSWORD);
export const adminSql = connect("toko_admin", process.env.DB_ADMIN_PASSWORD);
export const authSql = connect("toko_auth", process.env.DB_AUTH_PASSWORD);
