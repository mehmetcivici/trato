/**
 * Tedarikçi paneli ve vitrin yöntemlerinin sabit veri karşılığı. Vitrin okumaları sabit tedarikçilerden
 * gelir; panel (yazma, kendi ürünleri, şirket profili) sabit veride yok → `unavailable`.
 */
import { connection } from "next/server";
import type { DataSource } from "../source";
import { DataError } from "../types";
import { suppliers } from "./catalog";

type SupplierMethods = Pick<
  DataSource,
  | "listMyProducts"
  | "getMyProduct"
  | "saveProduct"
  | "setProductStatus"
  | "deleteProduct"
  | "lookupDuty"
  | "getMyCompany"
  | "updateMyCompany"
  | "requestVerification"
  | "getSupplierBySlug"
  | "listSuppliers"
  | "listSupplierReviews"
>;

const unavailable = async (): Promise<never> => {
  await connection();
  throw new DataError("unavailable");
};

export const supplierFixtures: SupplierMethods = {
  listMyProducts: unavailable,
  getMyProduct: unavailable,
  saveProduct: unavailable,
  setProductStatus: unavailable,
  deleteProduct: unavailable,
  lookupDuty: unavailable,
  getMyCompany: unavailable,
  updateMyCompany: unavailable,
  requestVerification: unavailable,
  async getSupplierBySlug(slug) {
    await connection();
    return suppliers.find((s) => s.slug === slug) ?? null;
  },
  async listSuppliers(filter) {
    await connection();
    return filter?.category ? suppliers.filter((s) => s.category_slugs.includes(filter.category!)) : suppliers;
  },
  async listSupplierReviews() {
    await connection();
    return [];
  },
};
