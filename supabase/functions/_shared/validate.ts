/// Shared strict server-side validators (W3a).
/// Single source of truth for email/phone gates adopted by print-quote,
/// pack-contact and pack-quote. Server is the strict floor; clients catch
/// up opportunistically.

export function isValidEmail(e: string): boolean {
  return e.length >= 3 && e.length <= 254 &&
    /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e);
}

/// Phone: international-friendly, digits-only after normalization.
/// Trim, strip spaces / dashes / parentheses, allow ONE optional leading
/// '+', then require 7-15 digits (E.164 caps at 15; 7 is the shortest
/// number we accept from export leads). Letters, '@', dots and any other
/// punctuation are rejected.
///
/// Deliberately NOT the Egyptian-only client rule
/// (packages/adawy_core/lib/src/validation/phone.dart): pack/print leads
/// include Gulf and European numbers, so the server stays a permissive
/// floor while the client keeps the strict local rule.
const phoneSeparatorRe = /[\s\-()]/g;
const phoneRe = /^\+?\d{7,15}$/;

export function isValidPhone(p: string): boolean {
  const v = p.trim().replace(phoneSeparatorRe, "");
  return phoneRe.test(v);
}
