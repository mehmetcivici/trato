---
title: "Cómo se calcula el costo puesto en Venezuela"
description: "Qué suma el costo estimado puesto en el puerto venezolano, con ejemplos calculados línea por línea, y qué costos y beneficios no incluye."
slug: "costo-puesto"
---

# Cómo se calcula el costo puesto en Venezuela

El precio FOB que fija el proveedor no es lo que le cuesta la mercancía cuando llega a Venezuela. {{brand}} muestra junto a cada precio FOB un **costo unitario estimado puesto en el puerto de destino** (por ejemplo, La Guaira). Esta página explica de qué se compone y cómo se calcula.

Es una estimación. No es una cotización ni un compromiso del proveedor ni de {{brand}}.

## Las partes del cálculo

1. **Mercancía (FOB).** Cantidad por precio unitario FOB. Si el proveedor tiene precios por tramos, se usa el precio del tramo que corresponde a su cantidad.
2. **Flete (estimado).** Se calcula con el volumen. A partir de las unidades por caja y el volumen de la caja que el proveedor cargó, el sistema obtiene los m³ de su pedido. Esos m³ se multiplican por el flete por m³ de la ruta (flete del contenedor dividido entre sus m³ útiles). Un contenedor de 40 pies High Cube tiene unos 68 m³ útiles; uno de 20 pies, unos 28 m³. Si la cantidad es grande, el cálculo se hace por contenedores completos y el resto como carga consolidada (LCL). El valor del flete es hoy una referencia de baja confianza (vea "Qué es estimado"). {{brand}} no vende ni organiza el transporte: el envío lo coordinan comprador y proveedor, y este flete sirve para comparar y planificar.
3. **Seguro.** Un porcentaje (0,5 % en los ejemplos) sobre mercancía más flete.
4. **Valor CIF.** Mercancía + flete + seguro. Es la base sobre la que se calcula el arancel.
5. **Arancel (derechos de importación).** Un porcentaje del valor CIF que depende del código arancelario del producto (HS/GTİP). El sistema usa la tasa más específica que tiene: la de la **subpartida** (los 4 o 6 primeros dígitos del código) si está registrada; si no, la del **capítulo** (los 2 primeros dígitos); si tampoco hay dato, una tasa por defecto de 15 % con rango de 0 a 40 %. Junto al porcentaje, la pantalla muestra el **rango** de tasas posible y un **nivel de confianza** (alta, media o baja). Cuando hay rango, el costo por unidad se muestra como "entre $X y $Y". Ejemplo: la pasta (subpartida 1902) tiene 40 %. La aduana aplica la tasa vigente; la clasificación definitiva la decide ella.
6. **Tasa por Determinación del Régimen Aduanero.** 1 % del valor CIF. En la pantalla del producto aparece como "tasa de régimen aduanero".
7. **IVA.** 16 %, sobre el valor CIF más arancel más tasa por Determinación del Régimen Aduanero.
8. **Total y costo por unidad.** La suma de todo lo anterior, dividida entre la cantidad.

El resultado se muestra en dólares y en bolívares al tipo de cambio oficial del BCV vigente en el momento del cálculo (con su fecha). Los bolívares son el total en dólares multiplicado por ese tipo de cambio.

## Ejemplo calculado

Datos del ejemplo (valores ilustrativos, no tarifas vigentes; el arancel de 12 % es un valor de muestra):

- Pedido: 2.400 unidades, FOB 3,10 USD por unidad.
- Embalaje: 12 unidades por caja, es decir 200 cajas de 0,045 m³ cada una.
- Ruta: Mersin → La Guaira, contenedor de 40HC con flete supuesto de 3.400 USD y 68 m³ útiles, es decir 50 USD por m³. Es un número redondo para el ejemplo, no la referencia que usa el sistema.
- Seguro 0,5 %, arancel 12 %, tasa por Determinación del Régimen Aduanero 1 %, IVA 16 %.

| Concepto | Cálculo | USD |
|---|---|---:|
| Mercancía FOB | 2.400 × 3,10 | 7.440,00 |
| Volumen | 200 cajas × 0,045 m³ | 9 m³ |
| Flete estimado | 9 m³ × 50 | 450,00 |
| Seguro | 0,5 % × (7.440,00 + 450,00) | 39,45 |
| **Valor CIF** | 7.440,00 + 450,00 + 39,45 | **7.929,45** |
| Arancel | 12 % × 7.929,45 | 951,53 |
| Tasa por Determinación del Régimen Aduanero | 1 % × 7.929,45 | 79,29 |
| Base del IVA | 7.929,45 + 951,53 + 79,29 | 8.960,27 |
| IVA | 16 % × 8.960,27 | 1.433,64 |
| **Total puesto en La Guaira** | 8.960,27 + 1.433,64 | **10.393,91** |
| **Costo por unidad** | 10.393,91 ÷ 2.400 | **≈ 4,33** |

Con FOB de 3,10, el costo estimado puesto es de unos 4,33 USD por unidad: alrededor de 40 % más. Los montos se redondean al centavo en cada línea.

### El mismo pedido con un arancel de 40 %

Si el producto fuera pasta (subpartida 1902, arancel 40 %) y todo lo demás fuera igual, solo cambian el arancel y lo que depende de él:

| Concepto | Cálculo | USD |
|---|---|---:|
| Valor CIF | igual que arriba | 7.929,45 |
| Arancel | 40 % × 7.929,45 | 3.171,78 |
| Tasa por Determinación del Régimen Aduanero | 1 % × 7.929,45 | 79,29 |
| Base del IVA | 7.929,45 + 3.171,78 + 79,29 | 11.180,52 |
| IVA | 16 % × 11.180,52 | 1.788,88 |
| **Total puesto en La Guaira** | 11.180,52 + 1.788,88 | **12.969,40** |
| **Costo por unidad** | 12.969,40 ÷ 2.400 | **≈ 5,40** |

El arancel pasa de 12 % a 40 % y el costo por unidad de 4,33 a 5,40 USD: unos 74 % sobre el FOB. Por eso importa el código arancelario que cargue el proveedor.

## Qué es estimado

- **El flete.** Hoy es una referencia de mercado con **baja confianza**: no se encontró una tarifa publicada y con fecha para contenedores desde Turquía, así que se toman como referencia ofertas de otras rutas hacia Venezuela. La pantalla del producto muestra la fecha y el nivel de confianza de esa referencia. No es una cotización de naviera ni un precio garantizado; confírmelo con el proveedor o con su agente de carga.
- **El arancel.** Es una tasa de referencia por subpartida o por capítulo, con su rango y su nivel de confianza. Algunas modificaciones recientes del arancel pueden no estar incorporadas. La clasificación definitiva la decide la aduana.
- **La tasa por Determinación del Régimen Aduanero y el IVA.** Son los porcentajes de referencia indicados arriba (1 % y 16 %).
- **El volumen.** Sale de los datos de embalaje que el proveedor cargó. Si esos datos cambian, la estimación cambia. Sin ellos no se puede estimar el flete ni el seguro.
- **El tipo de cambio.** Es el del BCV al momento del cálculo y varía.

## Qué no incluye

- **Acuerdos comerciales preferenciales.** El acuerdo comercial entre Turquía y Venezuela puede reducir el arancel de algunos productos si se presenta el certificado de origen, pero el cálculo no lo aplica.
- **Decretos de exoneración.** Venezuela ha eximido, por decreto y por periodos, parte del arancel y del IVA para ciertos códigos. El cálculo no los toma en cuenta; si su producto califica, el costo real puede ser menor.
- Transporte interno en Venezuela, del puerto a su depósito.
- Honorarios del agente o gestor aduanal.
- Gastos de puerto y terminal, almacenaje, demoras y desconsolidación.
- Permisos, registros y certificaciones previos que su producto pudiera requerir.
- Transporte interno en Turquía hasta el puerto, si el incoterm es EXW.
- Costos financieros y comisiones bancarias de su pago.

Para el costo real de su operación, sume esos conceptos a la estimación y confirme con su agente aduanal.
