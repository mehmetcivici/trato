"use server";

import { data, type OrderStatus, type PaymentMethod } from "@/data";
import { attempt, type Result } from "./result";

/**
 * Sipariş eylemleri. Geçiş kuralları ve yetki RPC'lerdedir (advance_order, report_payment …);
 * burada yalnız çağrı yapılır. Ekler istemciden doğrudan `docs/<order_id>/…` kovasına yüklenir,
 * yol buraya verilir (RPC yolun sipariş klasöründe olduğunu denetler).
 */

export async function advanceOrderAction(input: {
  order_id: string;
  status: OrderStatus;
  note?: string;
  attachment_path?: string | null;
  vessel?: string | null;
  bl_number?: string | null;
}): Promise<Result<void>> {
  return attempt(() =>
    data().advanceOrder({
      ...input,
      note: (input.note ?? "").trim().slice(0, 2000),
      vessel: input.vessel?.trim() || null,
      bl_number: input.bl_number?.trim() || null,
    }),
  );
}

export async function reportPaymentAction(input: {
  order_id: string;
  method: PaymentMethod;
  amount_usd: number;
  reference: string;
  proof_path: string | null;
}): Promise<Result<string>> {
  return attempt(() => data().reportPayment({ ...input, reference: input.reference.trim().slice(0, 200) }));
}

export async function confirmPaymentAction(paymentId: string): Promise<Result<void>> {
  return attempt(() => data().confirmPayment(paymentId));
}

export async function submitReviewAction(orderId: string, rating: number, comment: string): Promise<Result<void>> {
  return attempt(() => data().submitReview(orderId, rating, comment.trim()));
}
