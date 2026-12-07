import type es from "../es/common";
import { states } from "../states";

const common: typeof es = {
  meta: {
    title: "Turkish suppliers with landed cost in Venezuela",
    description:
      "B2B market Türkiye → Venezuela: FOB prices, estimated landed cost at La Guaira, Puerto Cabello and Maracaibo, purchase requests and quotes inside the chat.",
  },
  nav: {
    breadcrumb: "Breadcrumb",
    skip: "Skip to content",
    primary: "Main navigation",
    market: "Market",
    home: "Home",
    rfqs: "Requests",
    messages: "Messages",
    orders: "Orders",
    account: "Account",
    signIn: "Sign in",
    register: "Create account",
    unread: { one: "{n} unread", other: "{n} unread" },
  },
  search: {
    label: "Search products",
    placeholder: "Product, material or supplier",
    submit: "Search",
  },
  port: {
    label: "Destination port",
    short: "To",
  },
  lang: {
    label: "Language",
    names: { es: "Español", tr: "Türkçe", en: "English" },
  },
  fx: {
    line: "BCV {rate} Bs./USD",
    asOf: "as of {date}",
  },
  units: {
    pcs: { short: "pc", one: "piece", other: "pieces" },
    kg: { short: "kg", one: "kg", other: "kg" },
    m2: { short: "m²", one: "m²", other: "m²" },
    m: { short: "m", one: "m", other: "m" },
    set: { short: "set", one: "set", other: "sets" },
    box: { short: "case", one: "case", other: "cases" },
    ton: { short: "t", one: "tonne", other: "tonnes" },
  },
  common: {
    days: { one: "{n} day", other: "{n} days" },
    seeAll: "See all",
    loading: "Loading…",
    retry: "Retry",
    back: "Back",
    cancel: "Cancel",
    close: "Close",
    none: "—",
    optional: "optional",
    estimated: "Estimate",
    perUnit: "per {unit}",
  },
  price: {
    fob: "FOB",
    moq: "min. {qty}",
    fobAt: "FOB {port}",
    landed: "landed in {port}",
    landedLabel: "Estimated landed cost in {port}, minimum order",
    from: "from {qty}",
  },
  route: {
    aria: "From {from} to {to}, {days} in transit",
  },
  states: states.en,
  form: {
    required: "Required",
  },
};

export default common;
