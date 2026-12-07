import type es from "../es/notifications";

const notifications: typeof es = {
  notif: {
    title: "Notifications",
    bell: "Notifications",
    bellUnread: { one: "Notifications, {n} unread", other: "Notifications, {n} unread" },
    panel: "Latest notifications",
    markAll: "Mark all as read",
    viewAll: "View all",
    empty: "No notifications",
    emptyHint: "Quotes, order changes and payments show up here.",
    unread: "Unread",
    older: "Older",
    newer: "Newer",
    pageOf: "Page {n} of {m}",
    pagination: "Notification pages",
    generic: { title: "Notification", body: "Open the matching section for details." },
    methods: { zelle: "Zelle", usdt: "USDT", wire: "bank transfer", cash_usd: "cash USD", other: "other method" },
    kinds: {
      quote_received: {
        title: "New quote",
        titleNamed: "New quote from {name}",
        body: "Accept or decline it from the chat.",
        bodyTotal: "Total {total}. Accept or decline it from the chat.",
      },
      rfq_quote: {
        title: "Quote for your request",
        titleNamed: "{name} quoted your request",
        body: "Compare the quotes and reply from the chat.",
        bodyTotal: "Total {total}. Compare the quotes and reply from the chat.",
      },
      quote_accepted: {
        title: "Quote accepted",
        body: "The buyer accepted your quote and the order was created.",
        bodyTotal: "The buyer accepted your {total} quote and the order was created.",
      },
      quote_declined: {
        title: "Quote declined",
        body: "The buyer declined your quote. You can send another from the chat.",
        bodyTotal: "The buyer declined your {total} quote. You can send another from the chat.",
      },
      order_status: {
        title: "Order updated",
        titleNamed: "Order {number}: {status}",
        titleStatus: "Order: {status}",
        body: "Open the order for details.",
        bodyFrom: "Previous status: {from}.",
      },
      payment_reported: {
        title: "Payment reported",
        titleNamed: "Payment reported on {number}",
        body: "Check the proof and confirm once you receive the money.",
        bodyAmount: "{amount}. Check the proof and confirm once you receive the money.",
        bodyAmountMethod: "{amount} via {method}. Check the proof and confirm once you receive the money.",
      },
      payment_confirmed: {
        title: "Payment confirmed",
        titleNamed: "Payment confirmed on {number}",
        body: "The supplier confirmed your payment.",
        bodyAmount: "The supplier confirmed your {amount} payment.",
      },
      verification_result: {
        title: "Verification result",
        verified: "Your company {name} is now verified.",
        rejected: "Your company {name} was not verified.",
        pending: "Verification of {name} is under review.",
        body: "Check the status in your account.",
        bodyNote: "Note: {note}",
      },
    },
  },
};

export default notifications;
