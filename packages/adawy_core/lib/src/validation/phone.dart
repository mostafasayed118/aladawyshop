/// SW-2: the ONE Egyptian-mobile rule shared by every surface (shop
/// checkout, pack wizard + contact, print quote). Pure Dart, no Flutter.
///
/// Contract: null or empty-after-strip -> FALSE. Gate callers keep their
/// own optionality rules (shop checkout guards the empty field BEFORE
/// calling, pack/print gates treat FALSE as "field invalid") and their own
/// message getters. Trims, strips ALL spaces and dashes, then the shop
/// rule byte-for-byte: optional +20/00 country prefix, optional leading 0,
/// operator lead 1[0125], exactly 8 more digits.
library;

final RegExp _egyptMobileRe = RegExp(r'^(?:(?:\+|00)?20)?0?1[0125]\d{8}$');

final RegExp _mobileSeparatorRe = RegExp(r'[\s-]');

/// True when [raw] (trimmed, spaces and dashes stripped) is a valid
/// Egyptian mobile number under the shared shop rule.
bool isValidEgyptianPhone(String? raw) {
  final v = (raw ?? '').trim().replaceAll(_mobileSeparatorRe, '');
  if (v.isEmpty) return false;
  return _egyptMobileRe.hasMatch(v);
}
