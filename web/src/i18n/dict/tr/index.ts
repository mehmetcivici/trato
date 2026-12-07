import type { Dict } from "../es";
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

const tr: Dict = { ...common, ...market, ...rfqs, ...messages, ...orders, ...quotes, ...account, ...design, ...errors, ...auth, ...supplier, ...notifications, ...admin, ...guide };

export default tr;
