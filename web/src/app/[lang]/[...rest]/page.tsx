import { notFound } from "next/navigation";

/** Dil altındaki bilinmeyen yollar: dil kabuğu içinde 404 (not-found.tsx). */
export default function CatchAll() {
  notFound();
}
