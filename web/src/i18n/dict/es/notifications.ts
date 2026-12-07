const notifications = {
  notif: {
    title: "Notificaciones",
    bell: "Notificaciones",
    bellUnread: { one: "Notificaciones, {n} sin leer", other: "Notificaciones, {n} sin leer" },
    panel: "Últimas notificaciones",
    markAll: "Marcar todas como leídas",
    viewAll: "Ver todas",
    empty: "No tiene notificaciones",
    emptyHint: "Aquí aparecen las cotizaciones, los cambios de pedido y los pagos.",
    unread: "Sin leer",
    older: "Anteriores",
    newer: "Más recientes",
    pageOf: "Página {n} de {m}",
    pagination: "Paginación de notificaciones",
    generic: { title: "Notificación", body: "Abra la sección correspondiente para ver el detalle." },
    methods: { zelle: "Zelle", usdt: "USDT", wire: "transferencia", cash_usd: "efectivo USD", other: "otro medio" },
    kinds: {
      quote_received: {
        title: "Nueva cotización",
        titleNamed: "Nueva cotización de {name}",
        body: "Acéptela o recházela desde el chat.",
        bodyTotal: "Total {total}. Acéptela o recházela desde el chat.",
      },
      rfq_quote: {
        title: "Cotización para su solicitud",
        titleNamed: "{name} cotizó su solicitud",
        body: "Compare las cotizaciones y responda desde el chat.",
        bodyTotal: "Total {total}. Compare las cotizaciones y responda desde el chat.",
      },
      quote_accepted: {
        title: "Cotización aceptada",
        body: "El comprador aceptó su cotización y se creó el pedido.",
        bodyTotal: "El comprador aceptó su cotización de {total} y se creó el pedido.",
      },
      quote_declined: {
        title: "Cotización rechazada",
        body: "El comprador rechazó su cotización. Puede enviar otra desde el chat.",
        bodyTotal: "El comprador rechazó su cotización de {total}. Puede enviar otra desde el chat.",
      },
      order_status: {
        title: "Pedido actualizado",
        titleNamed: "Pedido {number}: {status}",
        titleStatus: "Pedido: {status}",
        body: "Abra el pedido para ver el detalle.",
        bodyFrom: "Estado anterior: {from}.",
      },
      payment_reported: {
        title: "Pago reportado",
        titleNamed: "Pago reportado en {number}",
        body: "Revise el comprobante y confírmelo cuando reciba el dinero.",
        bodyAmount: "{amount}. Revise el comprobante y confírmelo cuando reciba el dinero.",
        bodyAmountMethod: "{amount} por {method}. Revise el comprobante y confírmelo cuando reciba el dinero.",
      },
      payment_confirmed: {
        title: "Pago confirmado",
        titleNamed: "Pago confirmado en {number}",
        body: "El proveedor confirmó su pago.",
        bodyAmount: "El proveedor confirmó su pago de {amount}.",
      },
      verification_result: {
        title: "Resultado de verificación",
        verified: "Su empresa {name} fue verificada.",
        rejected: "Su empresa {name} no fue verificada.",
        pending: "Verificación de {name} en revisión.",
        body: "Revise el estado en su cuenta.",
        bodyNote: "Nota: {note}",
      },
    },
  },
};

export default notifications;
