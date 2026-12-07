import { states } from "../states";

const common = {
  meta: {
    title: "Proveedores de Turquía con costo puesto en Venezuela",
    description:
      "Mercado B2B Turquía → Venezuela: precios FOB, costo estimado puesto en La Guaira, Puerto Cabello y Maracaibo, solicitudes de compra y cotizaciones en el chat.",
  },
  nav: {
    breadcrumb: "Ruta de navegación",
    skip: "Saltar al contenido",
    primary: "Navegación principal",
    market: "Mercado",
    home: "Inicio",
    rfqs: "Solicitudes",
    messages: "Mensajes",
    orders: "Pedidos",
    account: "Cuenta",
    signIn: "Ingresar",
    register: "Crear cuenta",
    unread: { one: "{n} sin leer", other: "{n} sin leer" },
  },
  search: {
    label: "Buscar productos",
    placeholder: "Producto, material o proveedor",
    submit: "Buscar",
  },
  port: {
    label: "Puerto de destino",
    short: "Destino",
  },
  lang: {
    label: "Idioma",
    names: { es: "Español", tr: "Türkçe", en: "English" },
  },
  fx: {
    line: "BCV {rate} Bs./USD",
    asOf: "al {date}",
  },
  units: {
    pcs: { short: "und", one: "unidad", other: "unidades" },
    kg: { short: "kg", one: "kg", other: "kg" },
    m2: { short: "m²", one: "m²", other: "m²" },
    m: { short: "m", one: "m", other: "m" },
    set: { short: "juego", one: "juego", other: "juegos" },
    box: { short: "caja", one: "caja", other: "cajas" },
    ton: { short: "t", one: "tonelada", other: "toneladas" },
  },
  common: {
    days: { one: "{n} día", other: "{n} días" },
    seeAll: "Ver todo",
    loading: "Cargando…",
    retry: "Reintentar",
    back: "Volver",
    cancel: "Cancelar",
    close: "Cerrar",
    none: "—",
    optional: "opcional",
    estimated: "Estimado",
    perUnit: "por {unit}",
  },
  price: {
    fob: "FOB",
    moq: "mín. {qty}",
    fobAt: "FOB {port}",
    landed: "puesto en {port}",
    landedLabel: "Costo estimado puesto en {port}, pedido mínimo",
    from: "desde {qty}",
  },
  route: {
    aria: "De {from} a {to}, {days} de tránsito",
  },
  states: states.es,
  form: {
    required: "Obligatorio",
  },
};

export default common;
