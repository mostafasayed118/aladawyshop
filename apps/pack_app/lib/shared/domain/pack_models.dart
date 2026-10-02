// Domain models for pack_app — content mirrors aladawypack.com
// (analysis: docs/aladawypack-analysis.md). All user-visible copy lives
// as *_ar/*_en pairs here (data) or in AppStrings (UI chrome).

/// Catalog section, mirrors the site's three tabs.
enum ProductCategory { rolls, bags, specialty }

class PackProduct {
  final String slug;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final ProductCategory category;
  final String imageUrl;
  final String? layers;
  final String? materials;
  final String? colors;
  final String? finish;
  final String? closure;

  const PackProduct({
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    required this.descAr,
    required this.descEn,
    required this.category,
    required this.imageUrl,
    this.layers,
    this.materials,
    this.colors,
    this.finish,
    this.closure,
  });

  String name(String locale) => locale.startsWith('ar') ? nameAr : nameEn;
  String desc(String locale) => locale.startsWith('ar') ? descAr : descEn;
}

/// One bonded film in the laminate explainer (site: "Every bag is a stack").
class LaminateLayer {
  final int index;
  final String code;
  final String roleAr;
  final String roleEn;
  const LaminateLayer(this.index, this.code, this.roleAr, this.roleEn);
  String role(String locale) => locale.startsWith('ar') ? roleAr : roleEn;
}

class Partner {
  final String name;
  final String? logoUrl;
  const Partner(this.name, [this.logoUrl]);
}

class Person {
  final String nameAr;
  final String nameEn;
  final String roleAr;
  final String roleEn;
  final String? imageUrl;
  const Person(
    this.nameAr,
    this.nameEn,
    this.roleAr,
    this.roleEn, [
    this.imageUrl,
  ]);
  String name(String locale) => locale.startsWith('ar') ? nameAr : nameEn;
  String role(String locale) => locale.startsWith('ar') ? roleAr : roleEn;
}

/// The "How it is made" line: creative design -> print -> material -> make.
class ProcessStep {
  final int step;
  final String titleAr;
  final String titleEn;
  final String descAr;
  final String descEn;
  final String specAr;
  final String specEn;
  const ProcessStep(
    this.step,
    this.titleAr,
    this.titleEn,
    this.descAr,
    this.descEn,
    this.specAr,
    this.specEn,
  );
  String title(String locale) => locale.startsWith('ar') ? titleAr : titleEn;
  String desc(String locale) => locale.startsWith('ar') ? descAr : descEn;
  String spec(String locale) => locale.startsWith('ar') ? specAr : specEn;
}

/// A printing press (rotogravure / flexo) with its measurable specs.
class PressSpec {
  final String key;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;
  final Map<String, String> stats; // labelAr -> value (labels via AppStrings)
  const PressSpec(
    this.key,
    this.nameAr,
    this.nameEn,
    this.descAr,
    this.descEn,
    this.stats,
  );
  String name(String locale) => locale.startsWith('ar') ? nameAr : nameEn;
  String desc(String locale) => locale.startsWith('ar') ? descAr : descEn;
}

class SubstrateGroup {
  final String labelAr;
  final String labelEn;
  final List<String> items;
  const SubstrateGroup(this.labelAr, this.labelEn, this.items);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
}

class SupplierGroup {
  final String labelAr;
  final String labelEn;
  final List<String> items;
  const SupplierGroup(this.labelAr, this.labelEn, this.items);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
}

/// Headline figures from the home "By the numbers" strip.
class SiteNumbers {
  final int foundedYear;
  final int capacityTonsPerYear;
  final int printColors;
  final int maxWebWidthMm;
  const SiteNumbers({
    required this.foundedYear,
    required this.capacityTonsPerYear,
    required this.printColors,
    required this.maxWebWidthMm,
  });
}

/// Bag Builder wizard (phase 3): one selectable option in a step.
class BuildOption {
  final String id;
  final String labelAr;
  final String labelEn;
  final String? hintAr;
  final String? hintEn;
  const BuildOption(
    this.id,
    this.labelAr,
    this.labelEn, [
    this.hintAr,
    this.hintEn,
  ]);
  String label(String locale) => locale.startsWith('ar') ? labelAr : labelEn;
  String? hint(String locale) => locale.startsWith('ar') ? hintAr : hintEn;
}

/// Draft spec built by the 9-step wizard; ids reference [BuildOptions].
class BuildSpec {
  final String product;
  final String? layers;
  final String? shape;
  final String? quantity;
  final String? materialFamily;
  final String? finish;
  final String? size;
  final List<String> extras;
  final String firstName;
  final String lastName;
  final String company;
  final String country;
  final String email;
  final String phone;
  final String notes;
  const BuildSpec({
    this.product = '',
    this.layers,
    this.shape,
    this.quantity,
    this.materialFamily,
    this.finish,
    this.size,
    this.extras = const [],
    this.firstName = '',
    this.lastName = '',
    this.company = '',
    this.country = '',
    this.email = '',
    this.phone = '',
    this.notes = '',
  });

  BuildSpec copyWith({
    String? product,
    String? layers,
    String? shape,
    String? quantity,
    String? materialFamily,
    String? finish,
    String? size,
    List<String>? extras,
    String? firstName,
    String? lastName,
    String? company,
    String? country,
    String? email,
    String? phone,
    String? notes,
  }) => BuildSpec(
    product: product ?? this.product,
    layers: layers ?? this.layers,
    shape: shape ?? this.shape,
    quantity: quantity ?? this.quantity,
    materialFamily: materialFamily ?? this.materialFamily,
    finish: finish ?? this.finish,
    size: size ?? this.size,
    extras: extras ?? this.extras,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    company: company ?? this.company,
    country: country ?? this.country,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    notes: notes ?? this.notes,
  );
}
