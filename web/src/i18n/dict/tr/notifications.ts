import type es from "../es/notifications";

const notifications: typeof es = {
  notif: {
    title: "Bildirimler",
    bell: "Bildirimler",
    bellUnread: { one: "Bildirimler, {n} okunmamış", other: "Bildirimler, {n} okunmamış" },
    panel: "Son bildirimler",
    markAll: "Tümünü okundu yap",
    viewAll: "Tümünü gör",
    empty: "Bildiriminiz yok",
    emptyHint: "Teklifler, sipariş değişiklikleri ve ödemeler burada görünür.",
    unread: "Okunmamış",
    older: "Önceki",
    newer: "Daha yeni",
    pageOf: "Sayfa {n} / {m}",
    pagination: "Bildirim sayfaları",
    generic: { title: "Bildirim", body: "Ayrıntı için ilgili bölümü açın." },
    methods: { zelle: "Zelle", usdt: "USDT", wire: "havale", cash_usd: "nakit USD", other: "diğer yöntem" },
    kinds: {
      quote_received: {
        title: "Yeni teklif",
        titleNamed: "{name} yeni teklif gönderdi",
        body: "Sohbetten kabul edin ya da reddedin.",
        bodyTotal: "Toplam {total}. Sohbetten kabul edin ya da reddedin.",
      },
      rfq_quote: {
        title: "Talebinize teklif geldi",
        titleNamed: "{name} talebinize teklif verdi",
        body: "Teklifleri karşılaştırın ve sohbetten yanıtlayın.",
        bodyTotal: "Toplam {total}. Teklifleri karşılaştırın ve sohbetten yanıtlayın.",
      },
      quote_accepted: {
        title: "Teklif kabul edildi",
        body: "Alıcı teklifinizi kabul etti, sipariş oluşturuldu.",
        bodyTotal: "Alıcı {total} tutarındaki teklifinizi kabul etti, sipariş oluşturuldu.",
      },
      quote_declined: {
        title: "Teklif reddedildi",
        body: "Alıcı teklifinizi reddetti. Sohbetten yenisini gönderebilirsiniz.",
        bodyTotal: "Alıcı {total} tutarındaki teklifinizi reddetti. Sohbetten yenisini gönderebilirsiniz.",
      },
      order_status: {
        title: "Sipariş güncellendi",
        titleNamed: "{number} siparişi: {status}",
        titleStatus: "Sipariş: {status}",
        body: "Ayrıntı için siparişi açın.",
        bodyFrom: "Önceki durum: {from}.",
      },
      payment_reported: {
        title: "Ödeme bildirildi",
        titleNamed: "{number} siparişinde ödeme bildirildi",
        body: "Dekontu inceleyin, para size ulaşınca onaylayın.",
        bodyAmount: "{amount}. Dekontu inceleyin, para size ulaşınca onaylayın.",
        bodyAmountMethod: "{amount}, {method} ile. Dekontu inceleyin, para size ulaşınca onaylayın.",
      },
      payment_confirmed: {
        title: "Ödeme onaylandı",
        titleNamed: "{number} siparişinde ödeme onaylandı",
        body: "Tedarikçi ödemenizi onayladı.",
        bodyAmount: "Tedarikçi {amount} tutarındaki ödemenizi onayladı.",
      },
      verification_result: {
        title: "Doğrulama sonucu",
        verified: "{name} şirketiniz doğrulandı.",
        rejected: "{name} şirketiniz doğrulanmadı.",
        pending: "{name} doğrulaması inceleniyor.",
        body: "Durumu hesabınızdan görün.",
        bodyNote: "Not: {note}",
      },
    },
  },
};

export default notifications;
