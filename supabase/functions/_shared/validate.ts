/// Shared strict server-side validators (W3a).
/// Single source of truth for email/phone gates adopted by print-quote,
/// pack-contact and pack-quote. Server is the strict floor; clients catch
/// up opportunistically.

export function isValidEmail(e: string): boolean {
  return e.length >= 3 && e.length <= 254 &&
    /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e);
}

export function isValidPhone(p: string): boolean {
  return p.trim().length >= 6;
}
