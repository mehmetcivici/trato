---
title: "How the landed cost is calculated"
description: "What the estimated cost landed at a Venezuelan port adds up to, with worked examples line by line, and which costs and reliefs it leaves out."
slug: "costo-puesto"
---

# How the landed cost is calculated

The supplier's FOB price is not what the goods cost you once they reach Venezuela. Next to every FOB price, {{brand}} shows an **estimated unit cost landed at the destination port** (for example La Guaira). This page explains what it is made of and how it is calculated.

It is an estimate. It is not a quote, and neither the supplier nor {{brand}} commits to it.

## The parts of the calculation

1. **Goods (FOB).** Quantity times the FOB unit price. If the supplier has quantity tiers, the price of the tier that matches your quantity is used.
2. **Freight (estimated).** Calculated by volume. From the units per carton and the carton volume the supplier entered, the system gets the m³ of your order. That is multiplied by the route's freight per m³ (container freight divided by the container's usable m³). A 40 ft High Cube has about 68 usable m³; a 20 ft about 28. For large quantities the calculation uses whole containers and ships the remainder as consolidated cargo (LCL). The freight value is currently a low-confidence reference (see "What is estimated"). {{brand}} does not sell or arrange transport: buyer and supplier coordinate shipping, and this freight figure is for comparing and planning.
3. **Insurance.** A percentage (0.5% in the examples) of goods plus freight.
4. **CIF value.** Goods + freight + insurance. This is the amount the import duty is based on.
5. **Import duty.** A percentage of the CIF value that depends on the product's tariff code (HS/GTİP). The system uses the most specific rate it has: the **subheading** rate (the first 4 or 6 digits of the code) if one is on record; otherwise the **chapter** rate (the first 2 digits); if there is no data either, a default of 15% with a range of 0 to 40%. Next to the percentage, the screen shows the possible **range** of rates and a **confidence level** (high, medium or low). When there is a range, the unit cost is shown as "between $X and $Y". Example: pasta (subheading 1902) is 40%. Customs applies the rate in force and makes the final classification.
6. **Customs regime determination fee** (Tasa por Determinación del Régimen Aduanero). 1% of the CIF value. On the product page it appears as "customs regime fee".
7. **IVA.** 16%, charged on CIF value plus duty plus the customs regime determination fee.
8. **Total and unit cost.** The sum of all of the above, divided by the quantity.

The result is shown in US dollars and in bolívares at the official BCV rate at the time of calculation (with its date). The bolívar figure is the dollar total multiplied by that rate.

## Worked example

Example inputs (illustrative values, not current rates; the 12% duty is a sample value):

- Order: 2,400 units, FOB 3.10 USD per unit.
- Packing: 12 units per carton, so 200 cartons of 0.045 m³ each.
- Route: Mersin to La Guaira, 40HC container with an assumed freight of 3,400 USD and 68 usable m³, so 50 USD per m³. This is a round number for the example, not the reference the system uses.
- Insurance 0.5%, duty 12%, customs regime determination fee 1%, IVA 16%.

| Item | Calculation | USD |
|---|---|---:|
| Goods FOB | 2,400 × 3.10 | 7,440.00 |
| Volume | 200 cartons × 0.045 m³ | 9 m³ |
| Estimated freight | 9 m³ × 50 | 450.00 |
| Insurance | 0.5% × (7,440.00 + 450.00) | 39.45 |
| **CIF value** | 7,440.00 + 450.00 + 39.45 | **7,929.45** |
| Import duty | 12% × 7,929.45 | 951.53 |
| Customs regime determination fee | 1% × 7,929.45 | 79.29 |
| IVA base | 7,929.45 + 951.53 + 79.29 | 8,960.27 |
| IVA | 16% × 8,960.27 | 1,433.64 |
| **Total landed at La Guaira** | 8,960.27 + 1,433.64 | **10,393.91** |
| **Cost per unit** | 10,393.91 ÷ 2,400 | **≈ 4.33** |

With an FOB of 3.10, the estimated landed cost is about 4.33 USD per unit: roughly 40% more. Amounts are rounded to the cent on each line.

### The same order at a 40% duty

If the product were pasta (subheading 1902, duty 40%) and everything else stayed the same, only the duty and what depends on it change:

| Item | Calculation | USD |
|---|---|---:|
| CIF value | same as above | 7,929.45 |
| Import duty | 40% × 7,929.45 | 3,171.78 |
| Customs regime determination fee | 1% × 7,929.45 | 79.29 |
| IVA base | 7,929.45 + 3,171.78 + 79.29 | 11,180.52 |
| IVA | 16% × 11,180.52 | 1,788.88 |
| **Total landed at La Guaira** | 11,180.52 + 1,788.88 | **12,969.40** |
| **Cost per unit** | 12,969.40 ÷ 2,400 | **≈ 5.40** |

Going from 12% to 40% duty takes the unit cost from 4.33 to 5.40 USD: about 74% above FOB. That is why the tariff code the supplier enters matters.

## What is estimated

- **Freight.** Today it is a market reference with **low confidence**: no published, dated price for containers from Turkey could be found, so offers on other routes to Venezuela are used as the reference. The product page shows the date and confidence level of that reference. It is not a carrier quote or a guaranteed price; confirm it with the supplier or your freight forwarder.
- **Duty.** A reference rate by subheading or chapter, with its range and confidence level. Some recent tariff changes may not be included. Customs makes the final classification.
- **Customs regime determination fee and IVA.** The reference percentages above (1% and 16%).
- **Volume.** It comes from the packing data the supplier entered. If that data changes, so does the estimate. Without it, freight and insurance cannot be estimated.
- **Exchange rate.** The BCV rate at the time of calculation, which moves.

## What it does not include

- **Preferential trade agreements.** The trade agreement between Turkey and Venezuela can lower the duty on some products when a certificate of origin is presented, but the calculation does not apply it.
- **Exemption decrees.** Venezuela has exempted part of the duty and IVA on certain codes by decree, for set periods. The calculation does not take them into account; if your product qualifies, the real cost can be lower.
- Inland transport in Venezuela, from the port to your warehouse.
- Customs broker or agent fees.
- Port and terminal charges, storage, demurrage and container unloading.
- Prior permits, registrations and certificates your product may require.
- Inland transport in Turkey to the port, if the incoterm is EXW.
- Bank charges and financing costs on your payment.

For the real cost of your operation, add these items to the estimate and confirm with your customs broker.
