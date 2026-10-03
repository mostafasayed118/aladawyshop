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
  const PrintOption(this.id, this.labelAr, this.labelEn, [this.hintAr, this.hintEn]);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
  String? hint(String locale) => locale.startsWith('ar') ? hintAr : hintEn;
}

/// A named group of [PrintOption]s — one step of the future quote wizard.
class PrintOptionGroup {
  final String id;
  final String labelAr;
  final String labelEn;
  final List<PrintOption> options;
  const PrintOptionGroup(this.id, this.labelAr, this.labelEn, this.options);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
}
