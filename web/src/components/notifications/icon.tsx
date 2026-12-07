import { CreditCard, FileText, Package, Bell } from "lucide-react";
import type { NotifIcon } from "./describe";

const map = { quote: FileText, order: Package, payment: CreditCard, generic: Bell };

export function NotifKindIcon({ kind, className }: { kind: NotifIcon; className?: string }) {
  const Icon = map[kind];
  return <Icon aria-hidden className={className} strokeWidth={1.75} />;
}
