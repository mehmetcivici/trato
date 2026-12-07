import type { CompanyKind, OrderStatus } from "@/data/types";

/**
 * Hangi düğmelerin GÖRÜNECEĞİ (yalnız gösterim). Kural ve yetki veritabanındadır
 * (advance_order, report_payment, confirm_payment, submit_review); geçersiz bir çağrı
 * `invalid_transition` / `order_not_payable` döner ve arayüz bunu çevirir.
 */
export type SupplierStep = "proforma_sent" | "in_production" | "ready_to_ship" | "shipped" | "in_customs";

const SUPPLIER_NEXT: Partial<Record<OrderStatus, SupplierStep>> = {
  confirmed: "proforma_sent",
  payment_confirmed: "in_production",
  in_production: "ready_to_ship",
  ready_to_ship: "shipped",
  shipped: "in_customs",
};

export const CANCELLABLE: OrderStatus[] = ["confirmed", "proforma_sent", "payment_reported", "payment_confirmed", "in_production", "ready_to_ship"];
const PAYABLE_MORE: OrderStatus[] = ["payment_reported", "payment_confirmed", "in_production", "ready_to_ship"];

export type OrderUi = {
  supplierStep: SupplierStep | null;
  confirmPayments: boolean;
  pay: "first" | "more" | null;
  deliver: boolean;
  review: boolean;
  cancel: boolean;
};

export function orderUi(
  role: CompanyKind,
  status: OrderStatus,
  o: { pendingPayments: number; balance: number; reviewed: boolean },
): OrderUi {
  const supplier = role === "supplier";
  return {
    supplierStep: supplier ? (SUPPLIER_NEXT[status] ?? null) : null,
    confirmPayments: supplier && o.pendingPayments > 0 && status !== "cancelled",
    pay: supplier ? null : status === "proforma_sent" ? "first" : PAYABLE_MORE.includes(status) && o.balance > 0.004 ? "more" : null,
    deliver: !supplier && (status === "shipped" || status === "in_customs"),
    review: !supplier && status === "delivered" && !o.reviewed,
    cancel: CANCELLABLE.includes(status),
  };
}

/** Liste: sıradaki adım sizde mi? (ödeme ek kaydı ve iptal "eylem bekliyor" sayılmaz) */
export function needsMyAction(role: CompanyKind, status: OrderStatus, o: { pendingPayments: number; reviewed: boolean }): boolean {
  if (role === "supplier") return Boolean(SUPPLIER_NEXT[status]) || (o.pendingPayments > 0 && status !== "cancelled");
  return status === "proforma_sent" || status === "shipped" || status === "in_customs" || (status === "delivered" && !o.reviewed);
}
