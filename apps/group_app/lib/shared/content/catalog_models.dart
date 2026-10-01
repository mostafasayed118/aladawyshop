/// Typed offline catalogs for the group portfolio (Task G3) — pack's
/// 15-format catalogue and shop's 53-item B2B shelf, both bundled (COPY
/// rule: source apps untouched; provenance recorded in each file's meta).
library;

import 'group_content_models.dart';
class LaminateLayerInfo {
  final int index;
  final String code;
  final BiText role;
  const LaminateLayerInfo({
    required this.index,
    required this.code,
    required this.role,
  });
}

/// One pack format (aladawypack.com). Spec fields are site-verbatim
/// strings ("1–5", "10+", "press-to-close") — displayed as-is.
class PackProductInfo {
  final String slug;
  final BiText name;
  final BiText desc;
  final String category; // 'rolls' | 'bags' | 'specialty'
  final String image;
  final String? layers;
  final String? materials;
  final String? colors;
  final String? finish;
  final String? closure;
  final String companyId;
  const PackProductInfo({
    required this.slug,
    required this.name,
    required this.desc,
    required this.category,
    required this.image,
    required this.layers,
    required this.materials,
    required this.colors,
    required this.finish,
    required this.closure,
    required this.companyId,
  });

  /// Unified search-strip entry (ProductCard/search consumers).
  CatalogHit get hit => CatalogHit(
        companyId: companyId,
        slug: slug,
        isShop: false,
        name: name,
        categoryKey: category,
        image: image,
      );
}

/// One shop item (aladawyshop.com B2B shelf). category/unit are the site's
/// AR keys — EN display goes through AppStrings.categoryLabel/unitLabel
/// (the same map shop_app uses). Prices are EGP doubles (5.75 exists).
class ShopItemInfo {
  final String code;
  final BiText name;
  final String category; // AR key, e.g. 'مستلزمات المائدة'
  final double retail;
  final double wholesale;
  final String unit; // AR key, e.g. 'باكو'
  final String description; // AR (site ships AR-only descriptions)
  final int minQty;
  final int qtyMultiple;
  final bool bestSeller;
  final bool isNew;
  final String image;
  final String sourceUrl;
  final String companyId;
  const ShopItemInfo({
    required this.code,
    required this.name,
    required this.category,
    required this.retail,
    required this.wholesale,
    required this.unit,
    required this.description,
    required this.minQty,
    required this.qtyMultiple,
    required this.bestSeller,
    required this.isNew,
    required this.image,
    required this.sourceUrl,
    required this.companyId,
  });

  /// Unified search-strip entry (ProductCard/search consumers).
  CatalogHit get hit => CatalogHit(
        companyId: companyId,
        slug: code,
        isShop: true,
        name: name,
        categoryKey: category,
        image: image,
      );
}

/// Everything the catalogs feature: pack products + shop items + the
/// laminate layer list, ready for search/filter/detail.
class CatalogContent {
  final String source;
  final String capturedAt;
  final List<LaminateLayerInfo> laminateLayers;
  final List<PackProductInfo> packProducts;
  final List<ShopItemInfo> shopItems;
  const CatalogContent({
    required this.source,
    required this.capturedAt,
    required this.laminateLayers,
    required this.packProducts,
    required this.shopItems,
  });
}

/// One flat search hit across both catalogs — pack slug or shop code.
/// [categoryKey] is the raw content key ('rolls'|'bags'|'specialty' or the
/// shop's AR key); display goes through the AppStrings label maps.
class CatalogHit {
  final String companyId;
  final String slug;
  final bool isShop;
  final BiText name;
  final String categoryKey;
  final String image;
  const CatalogHit({
    required this.companyId,
    required this.slug,
    required this.isShop,
    required this.name,
    required this.categoryKey,
    required this.image,
  });

  @override
  bool operator ==(Object other) =>
      other is CatalogHit &&
      other.companyId == companyId &&
      other.slug == slug;

  @override
  int get hashCode => Object.hash(companyId, slug);
}
