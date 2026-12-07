/** Bildirim/hesap/favori/admin yöntemleri sabit veride yok (yalnız Supabase). */
import type { AccountMethods } from "../account-types";
import { DataError } from "../types";

const unavailable = async (): Promise<never> => {
  throw new DataError("unavailable");
};

export const accountFixtures: AccountMethods = {
  listNotifications: async () => ({ rows: [], total: 0, unread: 0 }),
  markNotificationRead: async () => {},
  markAllNotificationsRead: async () => {},
  getAccountDetail: async () => null,
  updateProfile: unavailable,
  setDataSaver: async () => {},
  updateCompany: unavailable,
  updateCompanyPrivate: unavailable,
  adminOverview: unavailable,
  adminListCompanies: unavailable,
  adminSetVerification: unavailable,
  requestVerification: unavailable,
};
