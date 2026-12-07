/**
 * Bildirim, hesap, favori ve admin veri tipleri (şema satırlarıyla birebir, snake_case).
 * DataSource'a `AccountMethods` olarak eklenir (data/source.ts).
 */
import type { L10n } from "@/i18n/l10n";
import type {
  AccountRole,
  CompanyKind,
  PortCode,
  Timestamp,
  Uuid,
  VerificationStatus,
} from "./types";

// ───────────── Bildirimler ─────────────

/** `notifications` satırı. `payload` türe göre değişir (docs/status/backend.md). */
export interface NotificationRow {
  id: Uuid;
  user_id: Uuid;
  kind: string;
  payload: Record<string, unknown>;
  read_at: Timestamp | null;
  created_at: Timestamp;
}

export interface NotificationPage {
  rows: NotificationRow[];
  /** Toplam bildirim sayısı (sayfalama). */
  total: number;
  /** Okunmamış sayısı. */
  unread: number;
}

// ───────────── Hesap ─────────────

export interface AccountProfile {
  id: Uuid;
  role: AccountRole;
  full_name: string;
  phone: string | null;
  whatsapp: string | null;
  locale: "es" | "tr" | "en";
  data_saver: boolean;
  created_at: Timestamp;
}

/** `companies` satırı (vitrin alanları). */
export interface AccountCompany {
  id: Uuid;
  kind: CompanyKind;
  name: string;
  slug: string;
  country: "TR" | "VE";
  region: string | null;
  city: string | null;
  about: L10n;
  website: string | null;
  founded_year: number | null;
  employees_range: string | null;
  export_since: number | null;
  main_port: PortCode | null;
  verification: VerificationStatus;
  verified_at: Timestamp | null;
  verification_requested_at: Timestamp | null;
}

/** `company_private` satırı (yalnız sahibi ve admin). */
export interface CompanyPrivate {
  tax_id: string | null;
  legal_name: string | null;
  address: string | null;
  /** Şirketin istek notu (request_verification). */
  verification_request_note: string | null;
  /** Admin notu. */
  verification_note: string | null;
}

export interface AccountDetail {
  email: string | null;
  profile: AccountProfile;
  company: AccountCompany | null;
  private: CompanyPrivate | null;
}

export interface ProfileUpdate {
  full_name: string;
  phone: string | null;
  whatsapp: string | null;
  locale: "es" | "tr" | "en";
}

/** Alıcı şirketi vitrin alanları (ad hariç; sütun yetkisi: name de yazılabilir ama bu ekranda değil). */
export interface CompanyUpdate {
  region: string | null;
  city: string | null;
  about: L10n;
  website: string | null;
  founded_year: number | null;
  employees_range: string | null;
  export_since: number | null;
  main_port: PortCode | null;
}

export interface CompanyPrivateUpdate {
  tax_id: string | null;
  legal_name: string | null;
  address: string | null;
}

// ───────────── Admin ─────────────

export interface AdminOverview {
  buyers: number;
  suppliers: number;
  pending: number;
  products: number;
  open_rfqs: number;
  orders: number;
}

/** `admin_verification_queue` görünümü satırı (yalnız admin). */
export interface AdminCompanyRow {
  id: Uuid;
  kind: CompanyKind;
  name: string;
  slug: string;
  country: "TR" | "VE";
  region: string | null;
  city: string | null;
  about: L10n;
  website: string | null;
  founded_year: number | null;
  employees_range: string | null;
  export_since: number | null;
  certifications: string[];
  verification: VerificationStatus;
  verified_at: Timestamp | null;
  verification_requested_at: Timestamp | null;
  created_at: Timestamp;
  legal_name: string | null;
  tax_id: string | null;
  address: string | null;
  verification_request_note: string | null;
  admin_note: string | null;
  product_count: number;
  active_product_count: number;
  owner_email: string | null;
  owner_name: string | null;
  owner_phone: string | null;
}

export interface AccountMethods {
  /** notifications (RLS: kendi satırları), created_at azalan; toplam + okunmamış sayısı */
  listNotifications(p: { limit: number; offset: number }): Promise<NotificationPage>;
  /** update notifications set read_at = now() where id = … (yalnız okunmamışsa) */
  markNotificationRead(id: Uuid): Promise<void>;
  /** update notifications set read_at = now() where read_at is null */
  markAllNotificationsRead(): Promise<void>;
  /** profiles + companies + company_private (kendi satırları) */
  getAccountDetail(): Promise<AccountDetail | null>;
  /** update profiles (full_name, phone, whatsapp, locale) */
  updateProfile(input: ProfileUpdate): Promise<void>;
  /** update profiles set data_saver */
  setDataSaver(on: boolean): Promise<void>;
  /** update companies (vitrin alanları) */
  updateCompany(input: CompanyUpdate): Promise<void>;
  /** update company_private (tax_id, legal_name, address) */
  updateCompanyPrivate(input: CompanyPrivateUpdate): Promise<void>;
  /** rpc('admin_overview') */
  adminOverview(): Promise<AdminOverview>;
  /** select * from admin_verification_queue */
  adminListCompanies(filter: { status: "pending" | "all" }): Promise<AdminCompanyRow[]>;
  /** rpc('request_verification', {p_note}) — şirket sahibi */
  requestVerification(note: string | null): Promise<void>;
  /** rpc('admin_set_verification', {p_company, p_status, p_note}) */
  adminSetVerification(companyId: Uuid, status: VerificationStatus, note: string | null): Promise<void>;
}
