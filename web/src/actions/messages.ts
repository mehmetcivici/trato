"use server";

import { data, type Message } from "@/data";
import { attempt, type Result } from "./result";

/** send_message — aynı client_id ile tekrar çağrı güvenlidir (çevrimdışı kuyruk). */
export async function sendMessageAction(input: {
  conversation_id: string;
  body: string;
  lang: "es" | "tr" | "en";
  client_id: string;
  kind?: "text" | "product";
  product_id?: string | null;
}): Promise<Result<Message>> {
  return attempt(() => data().sendMessage(input));
}

export async function markReadAction(conversationId: string): Promise<void> {
  await attempt(() => data().markConversationRead(conversationId));
}

/** respond_quote — kabulde sipariş id döner. */
export async function respondQuoteAction(quoteId: string, accept: boolean): Promise<Result<string | null>> {
  return attempt(() => data().respondQuote(quoteId, accept));
}
