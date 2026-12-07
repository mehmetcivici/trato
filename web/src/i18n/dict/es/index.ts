/**
 * Sözlük — İspanyolca (Venezuela iş dili, "usted"). Tip kaynağıdır.
 * Ad alanları ayrı dosyalarda (common, market, messages …): her özellik kendi dosyasına yazar.
 * Yeni ad alanı: dosyayı ekle, aşağıya ekle (yalnız ekleme), tr/en karşılığını yaz.
 */
import common from "./common";
import market from "./market";
import rfqs from "./rfqs";
import messages from "./messages";
import orders from "./orders";
import quotes from "./quotes";
import account from "./account";
import design from "./design";
import errors from "./errors";
import auth from "./auth";
import supplier from "./supplier";
import notifications from "./notifications";
import admin from "./admin";
import guide from "./guide";

const es = { ...common, ...market, ...rfqs, ...messages, ...orders, ...quotes, ...account, ...design, ...errors, ...auth, ...supplier, ...notifications, ...admin, ...guide };

export default es;
export type Dict = typeof es;
