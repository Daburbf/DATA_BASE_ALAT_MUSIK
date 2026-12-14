/**
 * FILE: src/repositories/orders.repository.ts
 * TUJUAN: Akses database pesanan: view/function baca dan procedure checkout/cancel.
 * PENANDA STRUKTUR: cari komentar [TANDA TAMBAH ...] untuk titik ekstensi.
 */

import type {
   CreateOrderDto,
   Order,
   OrderRawRow,
   OrderWithDetails,
} from "@models/orders.model";
import { sql } from "../database/db";

function mapOrder(row: Order): Order {
   return {
      ...row,
      total_items: Number(row.total_items),
      total_price: Number(row.total_price),
   };
}

export async function findAllOrders(): Promise<Order[]> {
   const rows = await sql<Order[]>`SELECT * FROM vw_all_orders`;
   return rows.map(mapOrder);
}

export async function findOrderById(id: number): Promise<OrderWithDetails | null> {
   const rows = await sql<OrderRawRow[]>`SELECT * FROM get_order_by_id(${id})`;

   if (!rows[0]) {
      return null;
   }

   const order: OrderWithDetails = {
      order_id: rows[0].order_id,
      user_id: rows[0].user_id,
      customer_name: rows[0].customer_name,
      order_date: rows[0].order_date,
      email: rows[0].email,
      items: [],
   };

   for (const row of rows) {
      if (row.order_detail_id !== null && row.alat_id !== null) {
         order.items.push({
            order_detail_id: row.order_detail_id,
            alat_id: row.alat_id,
            name: row.name ?? "Alat Musik",
            quantity: Number(row.quantity),
            price: Number(row.price),
            total_price: Number(row.total_price),
         });
      }
   }

   return order;
}

export async function findOrdersByUserId(userId: number): Promise<Order[]> {
   const rows = await sql<Order[]>`SELECT * FROM get_orders_by_user_id(${userId})`;
   return rows.map(mapOrder);
}

export async function createOrderCheckout(
   userId: number,
   data: CreateOrderDto,
): Promise<number> {
   const [result] = await sql<{ p_order_id: number }[]>`
      CALL process_order_checkout(${userId}, ${data.items}::JSONB, NULL)
   `;
   return result!.p_order_id;
}

export async function cancelOrderById(userId: number, orderId: number): Promise<string> {
   const [result] = await sql<{ p_result: string }[]>`
      CALL process_order_cancel(${userId}, ${orderId}, NULL)
   `;
   return result?.p_result ?? "Order canceled successfully";
}

// [TANDA TAMBAH QUERY ORDER] Tambahkan query/procedure order baru di atas baris ini.
