import type es from "../es/rfqs";

const rfqs: typeof es = {
  rfq: {
    title: "Requests for quotation",
    intro:
      "Buyers in Venezuela post what they need. Only suppliers can reply, with a quote in the chat; no cold messages.",
    qty: "Quantity",
    target: "Target price",
    dest: "Destination",
    neededBy: "Needed by",
    quotesCol: "Quotes",
    quotes: { one: "{n} quote", other: "{n} quotes" },
    noQuotes: "No quotes",
    buyer: "Buyer",
    buyerIn: "{region}",
    verifiedBuyer: "verified",
    published: "Posted",
    category: "Category",
    new: "Post a request",
    empty: "No open requests in this category.",
    emptyHint: "Post yours; verified suppliers will reply with a quote.",
    perUnit: "{price}/{unit}",
    form: {
      title: "New request",
      intro: "Describe the product with size, material and packing. It is posted without your company name.",
      fTitle: "What you need",
      fTitleHint: "E.g.: Hand towels 50×90 cm, 450 g/m²",
      fDetails: "Details",
      fDetailsHint: "Colours, certifications, labelling, shipping…",
      fCategory: "Category",
      fQty: "Quantity",
      fUnit: "Unit",
      fTarget: "Target FOB price (USD per unit)",
      fDest: "Destination port",
      fNeededBy: "Needed by",
      submit: "Post request",
      submitting: "Posting…",
      errTitle: "Write between 4 and 160 characters.",
      errQty: "Enter a quantity greater than zero, for example 1,000 or 2.5.",
      errTarget: "We couldn't read the price. Write it like 1.25 or 1,250.50.",
      errGeneric: "Could not post. Try again.",
      done: "Request posted.",
    },
  },
};

export default rfqs;
