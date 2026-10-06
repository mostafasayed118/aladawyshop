// Domain models for print_app — the print business line (company_id='print').
// All user-visible copy lives as *_ar/*_en pairs here (data) or in
// AppStrings (UI chrome) — mirrors the pack_app model discipline.

/// Catalog section: press work (offset), short-run (digital) and
/// wide-format (signage).
enum PrintCategory { offset, digital, signage }

class PrintProduct {
  final String slug;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final PrintCategory category;
  final String? paper;
  final String? sizes;
  final String? colors;
  final String? finish;
  final String? turnaround;

  const PrintProduct({
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.category,
    this.paper,
    this.sizes,
    this.colors,
    this.finish,
    this.turnaround,
  });

  String name(String locale) => locale.startsWith('ar') ? nameAr : nameEn;
  String desc(String locale) => locale.startsWith('ar') ? descAr : descEn;
}

/// One selectable option inside a builder step (quantity, paper, size,
/// finish) — the quote wizard consumes these in a later phase.
class PrintOption {
  final String id;
  final String labelAr;
  final String labelEn;
  final String? hintAr;
  final String? hintEn;
  const PrintOption(
    this.id,
    this.labelAr,
    this.labelEn, [
    this.hintAr,
    this.hintEn,
  ]);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
  String? hint(String locale) => locale.startsWith('ar') ? hintAr : hintEn;
}

/// A named group of [PrintOption]s — one step of the quote wizard.
class PrintOptionGroup {
  final String id;
  final String labelAr;
  final String labelEn;
  final List<PrintOption> options;
  const PrintOptionGroup(this.id, this.labelAr, this.labelEn, this.options);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
}

/// Draft spec built by the 5-step print quote wizard; ids reference
/// [printOptionGroups]. Mirrors pack's BuildSpec discipline, with the
/// house sentinel idiom (AUTH-HARDEN A1) for the NULLABLE fields
/// ([customSizeText], [company]): an OMITTED parameter preserves the
/// current value, an explicit `null` clears it. Non-nullable fields use
/// plain `??` (there is nothing to clear).
class PrintQuoteSpec {
  /// Catalog slug handed over via `/builder?from=<slug>` (product detail
  /// CTA) — read-only provenance, drives the summary turnaround row.
  final String fromProduct;
  final String? paper;
  final String? size;

  /// Free-text follow-up revealed when [size] == 'custom'; the size step's
  /// gate requires it non-empty in that case.
  final String? customSizeText;
  final String? finish;
  final String? quantity;
  final String firstName;
  final String lastName;

  /// Optional on the merged contact step.
  final String? company;
  final String email;
  final String phone;
  final String notes;

  const PrintQuoteSpec({
    this.fromProduct = '',
    this.paper,
    this.size,
    this.customSizeText,
    this.finish,
    this.quantity,
    this.firstName = '',
    this.lastName = '',
    this.company,
    this.email = '',
    this.phone = '',
    this.notes = '',
  });

  /// Sentinel marker for [copyWith] — house idiom (CartState/AuthState):
  /// never expose outside this class.
  static const Object _unset = Object();

  PrintQuoteSpec copyWith({
    String? fromProduct,
    String? paper,
    String? size,
    Object? customSizeText = _unset,
    String? finish,
    String? quantity,
    String? firstName,
    String? lastName,
    Object? company = _unset,
    String? email,
    String? phone,
    String? notes,
  }) => PrintQuoteSpec(
    fromProduct: fromProduct ?? this.fromProduct,
    paper: paper ?? this.paper,
    size: size ?? this.size,
    customSizeText: customSizeText == _unset
        ? this.customSizeText
        : customSizeText as String?,
    finish: finish ?? this.finish,
    quantity: quantity ?? this.quantity,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    company: company == _unset ? this.company : company as String?,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    notes: notes ?? this.notes,
  );
}
