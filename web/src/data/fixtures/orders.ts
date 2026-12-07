/** Teklif oluşturma + sipariş akışı sabit veride yok (yalnız Supabase); okuma yöntemleri boş döner. */
import type { DataSource } from "../source";
import { DataError } from "../types";

const unavailable = async (): Promise<never> => {
  throw new DataError("unavailable");
};

export const orderFixtures: Pick<
  DataSource,
  | "getQuoteComposer"
  | "listQuoteProducts"
  | "sendQuote"
  | "withdrawQuote"
  | "startConversationFromRfq"
  | "getRfq"
  | "listMyRfqs"
  | "getOrder"
  | "getOrderFlags"
  | "advanceOrder"
  | "reportPayment"
  | "confirmPayment"
  | "submitReview"
> = {
  getQuoteComposer: async () => null,
  listQuoteProducts: async () => [],
  sendQuote: unavailable,
  withdrawQuote: unavailable,
  startConversationFromRfq: unavailable,
  getRfq: async () => null,
  listMyRfqs: async () => [],
  getOrder: async () => null,
  getOrderFlags: async () => ({ pending_payment_orders: [], reviewed_orders: [] }),
  advanceOrder: unavailable,
  reportPayment: unavailable,
  confirmPayment: unavailable,
  submitReview: unavailable,
};
