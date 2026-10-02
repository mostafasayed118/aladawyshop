import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'catalog_models.dart';
import 'group_content_models.dart';

/// Loads the bundled business catalogs (assets/content/pack_products.json +
/// assets/content/shop_items.json), parses them ONCE, and hands out typed
/// [CatalogContent]. Same contract as [GroupContentRepository]: no network,
/// strict parsing, JSON-path errors (fail loud at dev time).
class CatalogRepository {
  static const _packPath = 'assets/content/pack_products.json';
  static const _shopPath = 'assets/content/shop_items.json';

  CatalogContent? _cache;

  Future<CatalogContent> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final packRaw =
        jsonDecode(await rootBundle.loadString(_packPath))
            as Map<String, Object?>;
    final shopRaw =
        jsonDecode(await rootBundle.loadString(_shopPath))
            as Map<String, Object?>;
    final packMeta = _map(packRaw['meta'], 'meta');
    final packCompanyId = _str(packMeta['companyId'], 'meta.companyId');
    final shopCompanyId = _str(
      _map(shopRaw['meta'], 'meta')['companyId'],
      'meta.companyId',
    );
    final rawLayers = _list(packRaw['laminateLayers'], 'laminateLayers');
    final rawPackProducts = _list(packRaw['products'], 'products');
    final rawShopItems = _list(shopRaw['items'], 'items');
    return _cache = CatalogContent(
      source: _str(packMeta['source'], 'meta.source'),
      capturedAt: _str(packMeta['capturedAt'], 'meta.capturedAt'),
      laminateLayers: [
        for (var i = 0; i < rawLayers.length; i++)
          _layer(
            _map(rawLayers[i], 'laminateLayers[$i]'),
            'laminateLayers[$i]',
          ),
      ],
      packProducts: [
        for (var i = 0; i < rawPackProducts.length; i++)
          _packProduct(
            packCompanyId,
            _map(rawPackProducts[i], 'products[$i]'),
            'products[$i]',
          ),
      ],
      shopItems: [
        for (var i = 0; i < rawShopItems.length; i++)
          _shopItem(
            shopCompanyId,
            _map(rawShopItems[i], 'items[$i]'),
            'items[$i]',
          ),
      ],
    );
  }

  // ── strict shape helpers ──────────────────────────────────────────────
  Never _fail(String path, String problem) =>
      throw FormatException('catalog asset at "$path": $problem');

  Map<String, Object?> _map(Object? value, String path) {
    if (value is Map<String, Object?>) return value;
    return _fail(path, 'expected an object');
  }

  List<Object?> _list(Object? value, String path) {
    if (value is List<Object?>) return value;
    return _fail(path, 'expected a list');
  }

  String _str(Object? value, String path) {
    if (value is String && value.isNotEmpty) return value;
    return _fail(path, 'expected a non-empty string');
  }

  int _int(Object? value, String path) {
    if (value is int) return value;
    return _fail(path, 'expected an int');
  }

  double _double(Object? value, String path) {
    if (value is num) return value.toDouble();
    return _fail(path, 'expected a number');
  }

  bool _bool(Object? value, String path) {
    if (value is bool) return value;
    return _fail(path, 'expected a bool');
  }

  BiText _bi(Object? value, String path) {
    final m = _map(value, path);
    return BiText(ar: _str(m['ar'], '$path.ar'), en: _str(m['en'], '$path.en'));
  }

  String? _strOpt(Object? value, String path) =>
      value == null ? null : _str(value, path);

  // ── parsers ───────────────────────────────────────────────────────────
  LaminateLayerInfo _layer(Map<String, Object?> m, String p) =>
      LaminateLayerInfo(
        index: _int(m['index'], '$p.index'),
        code: _str(m['code'], '$p.code'),
        role: _bi(m['role'], '$p.role'),
      );

  PackProductInfo _packProduct(
    String companyId,
    Map<String, Object?> m,
    String p,
  ) {
    final category = _str(m['category'], '$p.category');
    if (category != 'rolls' && category != 'bags' && category != 'specialty') {
      _fail('$p.category', 'unknown pack category "$category"');
    }
    return PackProductInfo(
      slug: _str(m['slug'], '$p.slug'),
      name: _bi(m['name'], '$p.name'),
      desc: _bi(m['desc'], '$p.desc'),
      category: category,
      image: _str(m['image'], '$p.image'),
      layers: _strOpt(m['layers'], '$p.layers'),
      materials: _strOpt(m['materials'], '$p.materials'),
      colors: _strOpt(m['colors'], '$p.colors'),
      finish: _strOpt(m['finish'], '$p.finish'),
      closure: _strOpt(m['closure'], '$p.closure'),
      companyId: companyId,
    );
  }

  ShopItemInfo _shopItem(String companyId, Map<String, Object?> m, String p) =>
      ShopItemInfo(
        code: _str(m['code'], '$p.code'),
        name: _bi(m['name'], '$p.name'),
        category: _str(m['category'], '$p.category'),
        retail: _double(m['retail'], '$p.retail'),
        wholesale: _double(m['wholesale'], '$p.wholesale'),
        unit: _str(m['unit'], '$p.unit'),
        description: _str(m['description'], '$p.description'),
        minQty: _int(m['minQty'], '$p.minQty'),
        qtyMultiple: _int(m['qtyMultiple'], '$p.qtyMultiple'),
        bestSeller: _bool(m['bestSeller'], '$p.bestSeller'),
        isNew: _bool(m['isNew'], '$p.isNew'),
        image: _str(m['image'], '$p.image'),
        sourceUrl: _str(m['sourceUrl'], '$p.sourceUrl'),
        companyId: companyId,
      );
}
