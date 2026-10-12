// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ProductsTable extends Products with TableInfo<$ProductsTable, Product> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProductsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _companyIdMeta = const VerificationMeta(
    'companyId',
  );
  @override
  late final GeneratedColumn<String> companyId = GeneratedColumn<String>(
    'company_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameArMeta = const VerificationMeta('nameAr');
  @override
  late final GeneratedColumn<String> nameAr = GeneratedColumn<String>(
    'name_ar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameEnMeta = const VerificationMeta('nameEn');
  @override
  late final GeneratedColumn<String> nameEn = GeneratedColumn<String>(
    'name_en',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryCodeMeta = const VerificationMeta(
    'categoryCode',
  );
  @override
  late final GeneratedColumn<String> categoryCode = GeneratedColumn<String>(
    'category_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _retailPriceMeta = const VerificationMeta(
    'retailPrice',
  );
  @override
  late final GeneratedColumn<double> retailPrice = GeneratedColumn<double>(
    'retail_price',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wholesalePriceMeta = const VerificationMeta(
    'wholesalePrice',
  );
  @override
  late final GeneratedColumn<double> wholesalePrice = GeneratedColumn<double>(
    'wholesale_price',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _imagePathMeta = const VerificationMeta(
    'imagePath',
  );
  @override
  late final GeneratedColumn<String> imagePath = GeneratedColumn<String>(
    'image_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bestSellerMeta = const VerificationMeta(
    'bestSeller',
  );
  @override
  late final GeneratedColumn<bool> bestSeller = GeneratedColumn<bool>(
    'best_seller',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("best_seller" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _minQtyMeta = const VerificationMeta('minQty');
  @override
  late final GeneratedColumn<int> minQty = GeneratedColumn<int>(
    'min_qty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _qtyMultipleMeta = const VerificationMeta(
    'qtyMultiple',
  );
  @override
  late final GeneratedColumn<int> qtyMultiple = GeneratedColumn<int>(
    'qty_multiple',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _isNewMeta = const VerificationMeta('isNew');
  @override
  late final GeneratedColumn<bool> isNew = GeneratedColumn<bool>(
    'is_new',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_new" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _optionsJsonMeta = const VerificationMeta(
    'optionsJson',
  );
  @override
  late final GeneratedColumn<String> optionsJson = GeneratedColumn<String>(
    'options_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverUpdatedAtMeta = const VerificationMeta(
    'serverUpdatedAt',
  );
  @override
  late final GeneratedColumn<int> serverUpdatedAt = GeneratedColumn<int>(
    'server_updated_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    companyId,
    code,
    nameAr,
    nameEn,
    category,
    categoryCode,
    retailPrice,
    wholesalePrice,
    unit,
    imagePath,
    bestSeller,
    description,
    minQty,
    qtyMultiple,
    isNew,
    sourceUrl,
    optionsJson,
    serverId,
    serverUpdatedAt,
    deletedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'products';
  @override
  VerificationContext validateIntegrity(
    Insertable<Product> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('company_id')) {
      context.handle(
        _companyIdMeta,
        companyId.isAcceptableOrUnknown(data['company_id']!, _companyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_companyIdMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name_ar')) {
      context.handle(
        _nameArMeta,
        nameAr.isAcceptableOrUnknown(data['name_ar']!, _nameArMeta),
      );
    } else if (isInserting) {
      context.missing(_nameArMeta);
    }
    if (data.containsKey('name_en')) {
      context.handle(
        _nameEnMeta,
        nameEn.isAcceptableOrUnknown(data['name_en']!, _nameEnMeta),
      );
    } else if (isInserting) {
      context.missing(_nameEnMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('category_code')) {
      context.handle(
        _categoryCodeMeta,
        categoryCode.isAcceptableOrUnknown(
          data['category_code']!,
          _categoryCodeMeta,
        ),
      );
    }
    if (data.containsKey('retail_price')) {
      context.handle(
        _retailPriceMeta,
        retailPrice.isAcceptableOrUnknown(
          data['retail_price']!,
          _retailPriceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_retailPriceMeta);
    }
    if (data.containsKey('wholesale_price')) {
      context.handle(
        _wholesalePriceMeta,
        wholesalePrice.isAcceptableOrUnknown(
          data['wholesale_price']!,
          _wholesalePriceMeta,
        ),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('image_path')) {
      context.handle(
        _imagePathMeta,
        imagePath.isAcceptableOrUnknown(data['image_path']!, _imagePathMeta),
      );
    }
    if (data.containsKey('best_seller')) {
      context.handle(
        _bestSellerMeta,
        bestSeller.isAcceptableOrUnknown(data['best_seller']!, _bestSellerMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('min_qty')) {
      context.handle(
        _minQtyMeta,
        minQty.isAcceptableOrUnknown(data['min_qty']!, _minQtyMeta),
      );
    }
    if (data.containsKey('qty_multiple')) {
      context.handle(
        _qtyMultipleMeta,
        qtyMultiple.isAcceptableOrUnknown(
          data['qty_multiple']!,
          _qtyMultipleMeta,
        ),
      );
    }
    if (data.containsKey('is_new')) {
      context.handle(
        _isNewMeta,
        isNew.isAcceptableOrUnknown(data['is_new']!, _isNewMeta),
      );
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    }
    if (data.containsKey('options_json')) {
      context.handle(
        _optionsJsonMeta,
        optionsJson.isAcceptableOrUnknown(
          data['options_json']!,
          _optionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
        _serverUpdatedAtMeta,
        serverUpdatedAt.isAcceptableOrUnknown(
          data['server_updated_at']!,
          _serverUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {companyId, code},
  ];
  @override
  Product map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Product(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      companyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}company_id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      nameAr: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_ar'],
      )!,
      nameEn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_en'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      categoryCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_code'],
      ),
      retailPrice: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}retail_price'],
      )!,
      wholesalePrice: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}wholesale_price'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      imagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_path'],
      )!,
      bestSeller: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}best_seller'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      minQty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}min_qty'],
      )!,
      qtyMultiple: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}qty_multiple'],
      )!,
      isNew: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_new'],
      )!,
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      ),
      optionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}options_json'],
      ),
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      ),
      serverUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_updated_at'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ProductsTable createAlias(String alias) {
    return $ProductsTable(attachedDatabase, alias);
  }
}

class Product extends DataClass implements Insertable<Product> {
  /// Local uuid v4 (stable across sync; server rows map via `server_id`).
  final String id;
  final String companyId;

  /// Store code from aladawyshop.com (unique per tenant, not global).
  final String code;
  final String nameAr;
  final String nameEn;
  final String category;

  /// TINT-CODE (v12): stable non-text category key  the presentation tint
  /// ladder keys off THIS code, never the seeded Arabic name (data-as-key
  /// coupling: a renamed category keeps its code and its tint). Nullable =
  /// additive-safe for the pull applier (it doesn't write the column, so
  /// pulled rows stay NULL); rows whose category isn't one of the six seeded
  /// families stay NULL  unknown names never invent codes. The ONLY
  /// name→code mapping lives in app_database.dart (productCategoryCodeByName),
  /// shared by the v12 upgrade arm and the fresh-install seed.
  final String? categoryCode;

  /// EGP. Wholesale null = no wholesale tier (retail-only shape —
  /// pricingShape(W2) → retailOnly, never silently re-priced to retail).
  /// On the real shelf (website handoff, catalog.json) 19 of 53 items carry
  /// a true wholesale tier (1.2–25% below retail), 24 price both tiers the
  /// same and 10 carry NO wholesale tier  bestSeller does NOT imply a lower
  /// wholesale (foil 363 is retail-only).
  final double retailPrice;
  final double? wholesalePrice;
  final String unit;
  final String imagePath;
  final bool bestSeller;

  /// D1 columns from the real catalog (aladawyshop.com, JSON-LD, 2026-09-29):
  final String? description;

  /// Order floor from the store list (مثال كوب شاي: 20 باكو، بمضاعفات 10).
  final int minQty;
  final int qtyMultiple;

  /// 'جديد' badge on the real shelf.
  final bool isNew;

  /// Product page on aladawyshop.com  provenance reference only.
  final String? sourceUrl;

  /// W3-DATA (v15): product options from the website (handoff catalog.json
  /// `options[]`)  colour/size/scent picks, price-independent (README
  /// §12.4). JSON-array TEXT encoding (mirrors notifications.payload):
  /// `[{"key":"size-1","ar":"صغير","en":"Small"},…]`. NULL = no options.
  /// Written by the fresh-install seed only  the pull applier carries no
  /// options yet (server contract out of scope), so seeded values survive
  /// pulls untouched.
  final String? optionsJson;
  final String? serverId;
  final int? serverUpdatedAt;
  final int? deletedAt;

  /// Local epoch-ms write clock (orders pages, feeds future merges).
  final int updatedAt;
  const Product({
    required this.id,
    required this.companyId,
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.category,
    this.categoryCode,
    required this.retailPrice,
    this.wholesalePrice,
    required this.unit,
    required this.imagePath,
    required this.bestSeller,
    this.description,
    required this.minQty,
    required this.qtyMultiple,
    required this.isNew,
    this.sourceUrl,
    this.optionsJson,
    this.serverId,
    this.serverUpdatedAt,
    this.deletedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['company_id'] = Variable<String>(companyId);
    map['code'] = Variable<String>(code);
    map['name_ar'] = Variable<String>(nameAr);
    map['name_en'] = Variable<String>(nameEn);
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || categoryCode != null) {
      map['category_code'] = Variable<String>(categoryCode);
    }
    map['retail_price'] = Variable<double>(retailPrice);
    if (!nullToAbsent || wholesalePrice != null) {
      map['wholesale_price'] = Variable<double>(wholesalePrice);
    }
    map['unit'] = Variable<String>(unit);
    map['image_path'] = Variable<String>(imagePath);
    map['best_seller'] = Variable<bool>(bestSeller);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    map['min_qty'] = Variable<int>(minQty);
    map['qty_multiple'] = Variable<int>(qtyMultiple);
    map['is_new'] = Variable<bool>(isNew);
    if (!nullToAbsent || sourceUrl != null) {
      map['source_url'] = Variable<String>(sourceUrl);
    }
    if (!nullToAbsent || optionsJson != null) {
      map['options_json'] = Variable<String>(optionsJson);
    }
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<String>(serverId);
    }
    if (!nullToAbsent || serverUpdatedAt != null) {
      map['server_updated_at'] = Variable<int>(serverUpdatedAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ProductsCompanion toCompanion(bool nullToAbsent) {
    return ProductsCompanion(
      id: Value(id),
      companyId: Value(companyId),
      code: Value(code),
      nameAr: Value(nameAr),
      nameEn: Value(nameEn),
      category: Value(category),
      categoryCode: categoryCode == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryCode),
      retailPrice: Value(retailPrice),
      wholesalePrice: wholesalePrice == null && nullToAbsent
          ? const Value.absent()
          : Value(wholesalePrice),
      unit: Value(unit),
      imagePath: Value(imagePath),
      bestSeller: Value(bestSeller),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      minQty: Value(minQty),
      qtyMultiple: Value(qtyMultiple),
      isNew: Value(isNew),
      sourceUrl: sourceUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceUrl),
      optionsJson: optionsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(optionsJson),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      serverUpdatedAt: serverUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(serverUpdatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Product.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Product(
      id: serializer.fromJson<String>(json['id']),
      companyId: serializer.fromJson<String>(json['companyId']),
      code: serializer.fromJson<String>(json['code']),
      nameAr: serializer.fromJson<String>(json['nameAr']),
      nameEn: serializer.fromJson<String>(json['nameEn']),
      category: serializer.fromJson<String>(json['category']),
      categoryCode: serializer.fromJson<String?>(json['categoryCode']),
      retailPrice: serializer.fromJson<double>(json['retailPrice']),
      wholesalePrice: serializer.fromJson<double?>(json['wholesalePrice']),
      unit: serializer.fromJson<String>(json['unit']),
      imagePath: serializer.fromJson<String>(json['imagePath']),
      bestSeller: serializer.fromJson<bool>(json['bestSeller']),
      description: serializer.fromJson<String?>(json['description']),
      minQty: serializer.fromJson<int>(json['minQty']),
      qtyMultiple: serializer.fromJson<int>(json['qtyMultiple']),
      isNew: serializer.fromJson<bool>(json['isNew']),
      sourceUrl: serializer.fromJson<String?>(json['sourceUrl']),
      optionsJson: serializer.fromJson<String?>(json['optionsJson']),
      serverId: serializer.fromJson<String?>(json['serverId']),
      serverUpdatedAt: serializer.fromJson<int?>(json['serverUpdatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'companyId': serializer.toJson<String>(companyId),
      'code': serializer.toJson<String>(code),
      'nameAr': serializer.toJson<String>(nameAr),
      'nameEn': serializer.toJson<String>(nameEn),
      'category': serializer.toJson<String>(category),
      'categoryCode': serializer.toJson<String?>(categoryCode),
      'retailPrice': serializer.toJson<double>(retailPrice),
      'wholesalePrice': serializer.toJson<double?>(wholesalePrice),
      'unit': serializer.toJson<String>(unit),
      'imagePath': serializer.toJson<String>(imagePath),
      'bestSeller': serializer.toJson<bool>(bestSeller),
      'description': serializer.toJson<String?>(description),
      'minQty': serializer.toJson<int>(minQty),
      'qtyMultiple': serializer.toJson<int>(qtyMultiple),
      'isNew': serializer.toJson<bool>(isNew),
      'sourceUrl': serializer.toJson<String?>(sourceUrl),
      'optionsJson': serializer.toJson<String?>(optionsJson),
      'serverId': serializer.toJson<String?>(serverId),
      'serverUpdatedAt': serializer.toJson<int?>(serverUpdatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Product copyWith({
    String? id,
    String? companyId,
    String? code,
    String? nameAr,
    String? nameEn,
    String? category,
    Value<String?> categoryCode = const Value.absent(),
    double? retailPrice,
    Value<double?> wholesalePrice = const Value.absent(),
    String? unit,
    String? imagePath,
    bool? bestSeller,
    Value<String?> description = const Value.absent(),
    int? minQty,
    int? qtyMultiple,
    bool? isNew,
    Value<String?> sourceUrl = const Value.absent(),
    Value<String?> optionsJson = const Value.absent(),
    Value<String?> serverId = const Value.absent(),
    Value<int?> serverUpdatedAt = const Value.absent(),
    Value<int?> deletedAt = const Value.absent(),
    int? updatedAt,
  }) => Product(
    id: id ?? this.id,
    companyId: companyId ?? this.companyId,
    code: code ?? this.code,
    nameAr: nameAr ?? this.nameAr,
    nameEn: nameEn ?? this.nameEn,
    category: category ?? this.category,
    categoryCode: categoryCode.present ? categoryCode.value : this.categoryCode,
    retailPrice: retailPrice ?? this.retailPrice,
    wholesalePrice: wholesalePrice.present
        ? wholesalePrice.value
        : this.wholesalePrice,
    unit: unit ?? this.unit,
    imagePath: imagePath ?? this.imagePath,
    bestSeller: bestSeller ?? this.bestSeller,
    description: description.present ? description.value : this.description,
    minQty: minQty ?? this.minQty,
    qtyMultiple: qtyMultiple ?? this.qtyMultiple,
    isNew: isNew ?? this.isNew,
    sourceUrl: sourceUrl.present ? sourceUrl.value : this.sourceUrl,
    optionsJson: optionsJson.present ? optionsJson.value : this.optionsJson,
    serverId: serverId.present ? serverId.value : this.serverId,
    serverUpdatedAt: serverUpdatedAt.present
        ? serverUpdatedAt.value
        : this.serverUpdatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Product copyWithCompanion(ProductsCompanion data) {
    return Product(
      id: data.id.present ? data.id.value : this.id,
      companyId: data.companyId.present ? data.companyId.value : this.companyId,
      code: data.code.present ? data.code.value : this.code,
      nameAr: data.nameAr.present ? data.nameAr.value : this.nameAr,
      nameEn: data.nameEn.present ? data.nameEn.value : this.nameEn,
      category: data.category.present ? data.category.value : this.category,
      categoryCode: data.categoryCode.present
          ? data.categoryCode.value
          : this.categoryCode,
      retailPrice: data.retailPrice.present
          ? data.retailPrice.value
          : this.retailPrice,
      wholesalePrice: data.wholesalePrice.present
          ? data.wholesalePrice.value
          : this.wholesalePrice,
      unit: data.unit.present ? data.unit.value : this.unit,
      imagePath: data.imagePath.present ? data.imagePath.value : this.imagePath,
      bestSeller: data.bestSeller.present
          ? data.bestSeller.value
          : this.bestSeller,
      description: data.description.present
          ? data.description.value
          : this.description,
      minQty: data.minQty.present ? data.minQty.value : this.minQty,
      qtyMultiple: data.qtyMultiple.present
          ? data.qtyMultiple.value
          : this.qtyMultiple,
      isNew: data.isNew.present ? data.isNew.value : this.isNew,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      optionsJson: data.optionsJson.present
          ? data.optionsJson.value
          : this.optionsJson,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Product(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('code: $code, ')
          ..write('nameAr: $nameAr, ')
          ..write('nameEn: $nameEn, ')
          ..write('category: $category, ')
          ..write('categoryCode: $categoryCode, ')
          ..write('retailPrice: $retailPrice, ')
          ..write('wholesalePrice: $wholesalePrice, ')
          ..write('unit: $unit, ')
          ..write('imagePath: $imagePath, ')
          ..write('bestSeller: $bestSeller, ')
          ..write('description: $description, ')
          ..write('minQty: $minQty, ')
          ..write('qtyMultiple: $qtyMultiple, ')
          ..write('isNew: $isNew, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('optionsJson: $optionsJson, ')
          ..write('serverId: $serverId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    companyId,
    code,
    nameAr,
    nameEn,
    category,
    categoryCode,
    retailPrice,
    wholesalePrice,
    unit,
    imagePath,
    bestSeller,
    description,
    minQty,
    qtyMultiple,
    isNew,
    sourceUrl,
    optionsJson,
    serverId,
    serverUpdatedAt,
    deletedAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Product &&
          other.id == this.id &&
          other.companyId == this.companyId &&
          other.code == this.code &&
          other.nameAr == this.nameAr &&
          other.nameEn == this.nameEn &&
          other.category == this.category &&
          other.categoryCode == this.categoryCode &&
          other.retailPrice == this.retailPrice &&
          other.wholesalePrice == this.wholesalePrice &&
          other.unit == this.unit &&
          other.imagePath == this.imagePath &&
          other.bestSeller == this.bestSeller &&
          other.description == this.description &&
          other.minQty == this.minQty &&
          other.qtyMultiple == this.qtyMultiple &&
          other.isNew == this.isNew &&
          other.sourceUrl == this.sourceUrl &&
          other.optionsJson == this.optionsJson &&
          other.serverId == this.serverId &&
          other.serverUpdatedAt == this.serverUpdatedAt &&
          other.deletedAt == this.deletedAt &&
          other.updatedAt == this.updatedAt);
}

class ProductsCompanion extends UpdateCompanion<Product> {
  final Value<String> id;
  final Value<String> companyId;
  final Value<String> code;
  final Value<String> nameAr;
  final Value<String> nameEn;
  final Value<String> category;
  final Value<String?> categoryCode;
  final Value<double> retailPrice;
  final Value<double?> wholesalePrice;
  final Value<String> unit;
  final Value<String> imagePath;
  final Value<bool> bestSeller;
  final Value<String?> description;
  final Value<int> minQty;
  final Value<int> qtyMultiple;
  final Value<bool> isNew;
  final Value<String?> sourceUrl;
  final Value<String?> optionsJson;
  final Value<String?> serverId;
  final Value<int?> serverUpdatedAt;
  final Value<int?> deletedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const ProductsCompanion({
    this.id = const Value.absent(),
    this.companyId = const Value.absent(),
    this.code = const Value.absent(),
    this.nameAr = const Value.absent(),
    this.nameEn = const Value.absent(),
    this.category = const Value.absent(),
    this.categoryCode = const Value.absent(),
    this.retailPrice = const Value.absent(),
    this.wholesalePrice = const Value.absent(),
    this.unit = const Value.absent(),
    this.imagePath = const Value.absent(),
    this.bestSeller = const Value.absent(),
    this.description = const Value.absent(),
    this.minQty = const Value.absent(),
    this.qtyMultiple = const Value.absent(),
    this.isNew = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.optionsJson = const Value.absent(),
    this.serverId = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProductsCompanion.insert({
    required String id,
    required String companyId,
    required String code,
    required String nameAr,
    required String nameEn,
    required String category,
    this.categoryCode = const Value.absent(),
    required double retailPrice,
    this.wholesalePrice = const Value.absent(),
    required String unit,
    this.imagePath = const Value.absent(),
    this.bestSeller = const Value.absent(),
    this.description = const Value.absent(),
    this.minQty = const Value.absent(),
    this.qtyMultiple = const Value.absent(),
    this.isNew = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.optionsJson = const Value.absent(),
    this.serverId = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       companyId = Value(companyId),
       code = Value(code),
       nameAr = Value(nameAr),
       nameEn = Value(nameEn),
       category = Value(category),
       retailPrice = Value(retailPrice),
       unit = Value(unit);
  static Insertable<Product> custom({
    Expression<String>? id,
    Expression<String>? companyId,
    Expression<String>? code,
    Expression<String>? nameAr,
    Expression<String>? nameEn,
    Expression<String>? category,
    Expression<String>? categoryCode,
    Expression<double>? retailPrice,
    Expression<double>? wholesalePrice,
    Expression<String>? unit,
    Expression<String>? imagePath,
    Expression<bool>? bestSeller,
    Expression<String>? description,
    Expression<int>? minQty,
    Expression<int>? qtyMultiple,
    Expression<bool>? isNew,
    Expression<String>? sourceUrl,
    Expression<String>? optionsJson,
    Expression<String>? serverId,
    Expression<int>? serverUpdatedAt,
    Expression<int>? deletedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (companyId != null) 'company_id': companyId,
      if (code != null) 'code': code,
      if (nameAr != null) 'name_ar': nameAr,
      if (nameEn != null) 'name_en': nameEn,
      if (category != null) 'category': category,
      if (categoryCode != null) 'category_code': categoryCode,
      if (retailPrice != null) 'retail_price': retailPrice,
      if (wholesalePrice != null) 'wholesale_price': wholesalePrice,
      if (unit != null) 'unit': unit,
      if (imagePath != null) 'image_path': imagePath,
      if (bestSeller != null) 'best_seller': bestSeller,
      if (description != null) 'description': description,
      if (minQty != null) 'min_qty': minQty,
      if (qtyMultiple != null) 'qty_multiple': qtyMultiple,
      if (isNew != null) 'is_new': isNew,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (optionsJson != null) 'options_json': optionsJson,
      if (serverId != null) 'server_id': serverId,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProductsCompanion copyWith({
    Value<String>? id,
    Value<String>? companyId,
    Value<String>? code,
    Value<String>? nameAr,
    Value<String>? nameEn,
    Value<String>? category,
    Value<String?>? categoryCode,
    Value<double>? retailPrice,
    Value<double?>? wholesalePrice,
    Value<String>? unit,
    Value<String>? imagePath,
    Value<bool>? bestSeller,
    Value<String?>? description,
    Value<int>? minQty,
    Value<int>? qtyMultiple,
    Value<bool>? isNew,
    Value<String?>? sourceUrl,
    Value<String?>? optionsJson,
    Value<String?>? serverId,
    Value<int?>? serverUpdatedAt,
    Value<int?>? deletedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return ProductsCompanion(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      code: code ?? this.code,
      nameAr: nameAr ?? this.nameAr,
      nameEn: nameEn ?? this.nameEn,
      category: category ?? this.category,
      categoryCode: categoryCode ?? this.categoryCode,
      retailPrice: retailPrice ?? this.retailPrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      unit: unit ?? this.unit,
      imagePath: imagePath ?? this.imagePath,
      bestSeller: bestSeller ?? this.bestSeller,
      description: description ?? this.description,
      minQty: minQty ?? this.minQty,
      qtyMultiple: qtyMultiple ?? this.qtyMultiple,
      isNew: isNew ?? this.isNew,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      optionsJson: optionsJson ?? this.optionsJson,
      serverId: serverId ?? this.serverId,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (companyId.present) {
      map['company_id'] = Variable<String>(companyId.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (nameAr.present) {
      map['name_ar'] = Variable<String>(nameAr.value);
    }
    if (nameEn.present) {
      map['name_en'] = Variable<String>(nameEn.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (categoryCode.present) {
      map['category_code'] = Variable<String>(categoryCode.value);
    }
    if (retailPrice.present) {
      map['retail_price'] = Variable<double>(retailPrice.value);
    }
    if (wholesalePrice.present) {
      map['wholesale_price'] = Variable<double>(wholesalePrice.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (imagePath.present) {
      map['image_path'] = Variable<String>(imagePath.value);
    }
    if (bestSeller.present) {
      map['best_seller'] = Variable<bool>(bestSeller.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (minQty.present) {
      map['min_qty'] = Variable<int>(minQty.value);
    }
    if (qtyMultiple.present) {
      map['qty_multiple'] = Variable<int>(qtyMultiple.value);
    }
    if (isNew.present) {
      map['is_new'] = Variable<bool>(isNew.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (optionsJson.present) {
      map['options_json'] = Variable<String>(optionsJson.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<int>(serverUpdatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProductsCompanion(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('code: $code, ')
          ..write('nameAr: $nameAr, ')
          ..write('nameEn: $nameEn, ')
          ..write('category: $category, ')
          ..write('categoryCode: $categoryCode, ')
          ..write('retailPrice: $retailPrice, ')
          ..write('wholesalePrice: $wholesalePrice, ')
          ..write('unit: $unit, ')
          ..write('imagePath: $imagePath, ')
          ..write('bestSeller: $bestSeller, ')
          ..write('description: $description, ')
          ..write('minQty: $minQty, ')
          ..write('qtyMultiple: $qtyMultiple, ')
          ..write('isNew: $isNew, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('optionsJson: $optionsJson, ')
          ..write('serverId: $serverId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuotesTable extends Quotes with TableInfo<$QuotesTable, Quote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _companyIdMeta = const VerificationMeta(
    'companyId',
  );
  @override
  late final GeneratedColumn<String> companyId = GeneratedColumn<String>(
    'company_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('draft'),
  );
  static const VerificationMeta _totalRetailMeta = const VerificationMeta(
    'totalRetail',
  );
  @override
  late final GeneratedColumn<double> totalRetail = GeneratedColumn<double>(
    'total_retail',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalWholesaleMeta = const VerificationMeta(
    'totalWholesale',
  );
  @override
  late final GeneratedColumn<double> totalWholesale = GeneratedColumn<double>(
    'total_wholesale',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _customerNameMeta = const VerificationMeta(
    'customerName',
  );
  @override
  late final GeneratedColumn<String> customerName = GeneratedColumn<String>(
    'customer_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customerPhoneMeta = const VerificationMeta(
    'customerPhone',
  );
  @override
  late final GeneratedColumn<String> customerPhone = GeneratedColumn<String>(
    'customer_phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deliveryAddressMeta = const VerificationMeta(
    'deliveryAddress',
  );
  @override
  late final GeneratedColumn<String> deliveryAddress = GeneratedColumn<String>(
    'delivery_address',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deliverySlotMeta = const VerificationMeta(
    'deliverySlot',
  );
  @override
  late final GeneratedColumn<String> deliverySlot = GeneratedColumn<String>(
    'delivery_slot',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
    'tier',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverUpdatedAtMeta = const VerificationMeta(
    'serverUpdatedAt',
  );
  @override
  late final GeneratedColumn<int> serverUpdatedAt = GeneratedColumn<int>(
    'server_updated_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    companyId,
    status,
    totalRetail,
    totalWholesale,
    customerName,
    customerPhone,
    deliveryAddress,
    deliverySlot,
    tier,
    createdAt,
    serverId,
    serverUpdatedAt,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quotes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Quote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('company_id')) {
      context.handle(
        _companyIdMeta,
        companyId.isAcceptableOrUnknown(data['company_id']!, _companyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_companyIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('total_retail')) {
      context.handle(
        _totalRetailMeta,
        totalRetail.isAcceptableOrUnknown(
          data['total_retail']!,
          _totalRetailMeta,
        ),
      );
    }
    if (data.containsKey('total_wholesale')) {
      context.handle(
        _totalWholesaleMeta,
        totalWholesale.isAcceptableOrUnknown(
          data['total_wholesale']!,
          _totalWholesaleMeta,
        ),
      );
    }
    if (data.containsKey('customer_name')) {
      context.handle(
        _customerNameMeta,
        customerName.isAcceptableOrUnknown(
          data['customer_name']!,
          _customerNameMeta,
        ),
      );
    }
    if (data.containsKey('customer_phone')) {
      context.handle(
        _customerPhoneMeta,
        customerPhone.isAcceptableOrUnknown(
          data['customer_phone']!,
          _customerPhoneMeta,
        ),
      );
    }
    if (data.containsKey('delivery_address')) {
      context.handle(
        _deliveryAddressMeta,
        deliveryAddress.isAcceptableOrUnknown(
          data['delivery_address']!,
          _deliveryAddressMeta,
        ),
      );
    }
    if (data.containsKey('delivery_slot')) {
      context.handle(
        _deliverySlotMeta,
        deliverySlot.isAcceptableOrUnknown(
          data['delivery_slot']!,
          _deliverySlotMeta,
        ),
      );
    }
    if (data.containsKey('tier')) {
      context.handle(
        _tierMeta,
        tier.isAcceptableOrUnknown(data['tier']!, _tierMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
        _serverUpdatedAtMeta,
        serverUpdatedAt.isAcceptableOrUnknown(
          data['server_updated_at']!,
          _serverUpdatedAtMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Quote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Quote(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      companyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}company_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      totalRetail: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_retail'],
      )!,
      totalWholesale: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}total_wholesale'],
      )!,
      customerName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}customer_name'],
      ),
      customerPhone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}customer_phone'],
      ),
      deliveryAddress: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_address'],
      ),
      deliverySlot: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_slot'],
      ),
      tier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      ),
      serverUpdatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_updated_at'],
      ),
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $QuotesTable createAlias(String alias) {
    return $QuotesTable(attachedDatabase, alias);
  }
}

class Quote extends DataClass implements Insertable<Quote> {
  final String id;
  final String companyId;

  /// `draft` | `sent` (lifecycle grows in T9  no enum yet).
  final String status;
  final double totalRetail;
  final double totalWholesale;
  final String? customerName;
  final String? customerPhone;
  final String? deliveryAddress;
  final String? deliverySlot;

  /// QUOTES-TIER (schema v17): the quote-level tier  mirrors the server
  /// `quotes.tier` column (TIER-BRIDGE 2026-10-07). NULL = legacy local row
  /// / pre-migration server page / server both-totals row (the
  /// unambiguous-only backfill skipped them)  the tier is then INFERRED
  /// (`resolveWholesale`); a stored value decides without the totals
  /// proximity guesswork.
  final String? tier;
  final int createdAt;
  final String? serverId;
  final int? serverUpdatedAt;
  final int? deletedAt;
  const Quote({
    required this.id,
    required this.companyId,
    required this.status,
    required this.totalRetail,
    required this.totalWholesale,
    this.customerName,
    this.customerPhone,
    this.deliveryAddress,
    this.deliverySlot,
    this.tier,
    required this.createdAt,
    this.serverId,
    this.serverUpdatedAt,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['company_id'] = Variable<String>(companyId);
    map['status'] = Variable<String>(status);
    map['total_retail'] = Variable<double>(totalRetail);
    map['total_wholesale'] = Variable<double>(totalWholesale);
    if (!nullToAbsent || customerName != null) {
      map['customer_name'] = Variable<String>(customerName);
    }
    if (!nullToAbsent || customerPhone != null) {
      map['customer_phone'] = Variable<String>(customerPhone);
    }
    if (!nullToAbsent || deliveryAddress != null) {
      map['delivery_address'] = Variable<String>(deliveryAddress);
    }
    if (!nullToAbsent || deliverySlot != null) {
      map['delivery_slot'] = Variable<String>(deliverySlot);
    }
    if (!nullToAbsent || tier != null) {
      map['tier'] = Variable<String>(tier);
    }
    map['created_at'] = Variable<int>(createdAt);
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<String>(serverId);
    }
    if (!nullToAbsent || serverUpdatedAt != null) {
      map['server_updated_at'] = Variable<int>(serverUpdatedAt);
    }
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  QuotesCompanion toCompanion(bool nullToAbsent) {
    return QuotesCompanion(
      id: Value(id),
      companyId: Value(companyId),
      status: Value(status),
      totalRetail: Value(totalRetail),
      totalWholesale: Value(totalWholesale),
      customerName: customerName == null && nullToAbsent
          ? const Value.absent()
          : Value(customerName),
      customerPhone: customerPhone == null && nullToAbsent
          ? const Value.absent()
          : Value(customerPhone),
      deliveryAddress: deliveryAddress == null && nullToAbsent
          ? const Value.absent()
          : Value(deliveryAddress),
      deliverySlot: deliverySlot == null && nullToAbsent
          ? const Value.absent()
          : Value(deliverySlot),
      tier: tier == null && nullToAbsent ? const Value.absent() : Value(tier),
      createdAt: Value(createdAt),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      serverUpdatedAt: serverUpdatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(serverUpdatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory Quote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Quote(
      id: serializer.fromJson<String>(json['id']),
      companyId: serializer.fromJson<String>(json['companyId']),
      status: serializer.fromJson<String>(json['status']),
      totalRetail: serializer.fromJson<double>(json['totalRetail']),
      totalWholesale: serializer.fromJson<double>(json['totalWholesale']),
      customerName: serializer.fromJson<String?>(json['customerName']),
      customerPhone: serializer.fromJson<String?>(json['customerPhone']),
      deliveryAddress: serializer.fromJson<String?>(json['deliveryAddress']),
      deliverySlot: serializer.fromJson<String?>(json['deliverySlot']),
      tier: serializer.fromJson<String?>(json['tier']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      serverId: serializer.fromJson<String?>(json['serverId']),
      serverUpdatedAt: serializer.fromJson<int?>(json['serverUpdatedAt']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'companyId': serializer.toJson<String>(companyId),
      'status': serializer.toJson<String>(status),
      'totalRetail': serializer.toJson<double>(totalRetail),
      'totalWholesale': serializer.toJson<double>(totalWholesale),
      'customerName': serializer.toJson<String?>(customerName),
      'customerPhone': serializer.toJson<String?>(customerPhone),
      'deliveryAddress': serializer.toJson<String?>(deliveryAddress),
      'deliverySlot': serializer.toJson<String?>(deliverySlot),
      'tier': serializer.toJson<String?>(tier),
      'createdAt': serializer.toJson<int>(createdAt),
      'serverId': serializer.toJson<String?>(serverId),
      'serverUpdatedAt': serializer.toJson<int?>(serverUpdatedAt),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  Quote copyWith({
    String? id,
    String? companyId,
    String? status,
    double? totalRetail,
    double? totalWholesale,
    Value<String?> customerName = const Value.absent(),
    Value<String?> customerPhone = const Value.absent(),
    Value<String?> deliveryAddress = const Value.absent(),
    Value<String?> deliverySlot = const Value.absent(),
    Value<String?> tier = const Value.absent(),
    int? createdAt,
    Value<String?> serverId = const Value.absent(),
    Value<int?> serverUpdatedAt = const Value.absent(),
    Value<int?> deletedAt = const Value.absent(),
  }) => Quote(
    id: id ?? this.id,
    companyId: companyId ?? this.companyId,
    status: status ?? this.status,
    totalRetail: totalRetail ?? this.totalRetail,
    totalWholesale: totalWholesale ?? this.totalWholesale,
    customerName: customerName.present ? customerName.value : this.customerName,
    customerPhone: customerPhone.present
        ? customerPhone.value
        : this.customerPhone,
    deliveryAddress: deliveryAddress.present
        ? deliveryAddress.value
        : this.deliveryAddress,
    deliverySlot: deliverySlot.present ? deliverySlot.value : this.deliverySlot,
    tier: tier.present ? tier.value : this.tier,
    createdAt: createdAt ?? this.createdAt,
    serverId: serverId.present ? serverId.value : this.serverId,
    serverUpdatedAt: serverUpdatedAt.present
        ? serverUpdatedAt.value
        : this.serverUpdatedAt,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  Quote copyWithCompanion(QuotesCompanion data) {
    return Quote(
      id: data.id.present ? data.id.value : this.id,
      companyId: data.companyId.present ? data.companyId.value : this.companyId,
      status: data.status.present ? data.status.value : this.status,
      totalRetail: data.totalRetail.present
          ? data.totalRetail.value
          : this.totalRetail,
      totalWholesale: data.totalWholesale.present
          ? data.totalWholesale.value
          : this.totalWholesale,
      customerName: data.customerName.present
          ? data.customerName.value
          : this.customerName,
      customerPhone: data.customerPhone.present
          ? data.customerPhone.value
          : this.customerPhone,
      deliveryAddress: data.deliveryAddress.present
          ? data.deliveryAddress.value
          : this.deliveryAddress,
      deliverySlot: data.deliverySlot.present
          ? data.deliverySlot.value
          : this.deliverySlot,
      tier: data.tier.present ? data.tier.value : this.tier,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Quote(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('status: $status, ')
          ..write('totalRetail: $totalRetail, ')
          ..write('totalWholesale: $totalWholesale, ')
          ..write('customerName: $customerName, ')
          ..write('customerPhone: $customerPhone, ')
          ..write('deliveryAddress: $deliveryAddress, ')
          ..write('deliverySlot: $deliverySlot, ')
          ..write('tier: $tier, ')
          ..write('createdAt: $createdAt, ')
          ..write('serverId: $serverId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    companyId,
    status,
    totalRetail,
    totalWholesale,
    customerName,
    customerPhone,
    deliveryAddress,
    deliverySlot,
    tier,
    createdAt,
    serverId,
    serverUpdatedAt,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Quote &&
          other.id == this.id &&
          other.companyId == this.companyId &&
          other.status == this.status &&
          other.totalRetail == this.totalRetail &&
          other.totalWholesale == this.totalWholesale &&
          other.customerName == this.customerName &&
          other.customerPhone == this.customerPhone &&
          other.deliveryAddress == this.deliveryAddress &&
          other.deliverySlot == this.deliverySlot &&
          other.tier == this.tier &&
          other.createdAt == this.createdAt &&
          other.serverId == this.serverId &&
          other.serverUpdatedAt == this.serverUpdatedAt &&
          other.deletedAt == this.deletedAt);
}

class QuotesCompanion extends UpdateCompanion<Quote> {
  final Value<String> id;
  final Value<String> companyId;
  final Value<String> status;
  final Value<double> totalRetail;
  final Value<double> totalWholesale;
  final Value<String?> customerName;
  final Value<String?> customerPhone;
  final Value<String?> deliveryAddress;
  final Value<String?> deliverySlot;
  final Value<String?> tier;
  final Value<int> createdAt;
  final Value<String?> serverId;
  final Value<int?> serverUpdatedAt;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const QuotesCompanion({
    this.id = const Value.absent(),
    this.companyId = const Value.absent(),
    this.status = const Value.absent(),
    this.totalRetail = const Value.absent(),
    this.totalWholesale = const Value.absent(),
    this.customerName = const Value.absent(),
    this.customerPhone = const Value.absent(),
    this.deliveryAddress = const Value.absent(),
    this.deliverySlot = const Value.absent(),
    this.tier = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.serverId = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuotesCompanion.insert({
    required String id,
    required String companyId,
    this.status = const Value.absent(),
    this.totalRetail = const Value.absent(),
    this.totalWholesale = const Value.absent(),
    this.customerName = const Value.absent(),
    this.customerPhone = const Value.absent(),
    this.deliveryAddress = const Value.absent(),
    this.deliverySlot = const Value.absent(),
    this.tier = const Value.absent(),
    required int createdAt,
    this.serverId = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       companyId = Value(companyId),
       createdAt = Value(createdAt);
  static Insertable<Quote> custom({
    Expression<String>? id,
    Expression<String>? companyId,
    Expression<String>? status,
    Expression<double>? totalRetail,
    Expression<double>? totalWholesale,
    Expression<String>? customerName,
    Expression<String>? customerPhone,
    Expression<String>? deliveryAddress,
    Expression<String>? deliverySlot,
    Expression<String>? tier,
    Expression<int>? createdAt,
    Expression<String>? serverId,
    Expression<int>? serverUpdatedAt,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (companyId != null) 'company_id': companyId,
      if (status != null) 'status': status,
      if (totalRetail != null) 'total_retail': totalRetail,
      if (totalWholesale != null) 'total_wholesale': totalWholesale,
      if (customerName != null) 'customer_name': customerName,
      if (customerPhone != null) 'customer_phone': customerPhone,
      if (deliveryAddress != null) 'delivery_address': deliveryAddress,
      if (deliverySlot != null) 'delivery_slot': deliverySlot,
      if (tier != null) 'tier': tier,
      if (createdAt != null) 'created_at': createdAt,
      if (serverId != null) 'server_id': serverId,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuotesCompanion copyWith({
    Value<String>? id,
    Value<String>? companyId,
    Value<String>? status,
    Value<double>? totalRetail,
    Value<double>? totalWholesale,
    Value<String?>? customerName,
    Value<String?>? customerPhone,
    Value<String?>? deliveryAddress,
    Value<String?>? deliverySlot,
    Value<String?>? tier,
    Value<int>? createdAt,
    Value<String?>? serverId,
    Value<int?>? serverUpdatedAt,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return QuotesCompanion(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      status: status ?? this.status,
      totalRetail: totalRetail ?? this.totalRetail,
      totalWholesale: totalWholesale ?? this.totalWholesale,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      deliverySlot: deliverySlot ?? this.deliverySlot,
      tier: tier ?? this.tier,
      createdAt: createdAt ?? this.createdAt,
      serverId: serverId ?? this.serverId,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (companyId.present) {
      map['company_id'] = Variable<String>(companyId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (totalRetail.present) {
      map['total_retail'] = Variable<double>(totalRetail.value);
    }
    if (totalWholesale.present) {
      map['total_wholesale'] = Variable<double>(totalWholesale.value);
    }
    if (customerName.present) {
      map['customer_name'] = Variable<String>(customerName.value);
    }
    if (customerPhone.present) {
      map['customer_phone'] = Variable<String>(customerPhone.value);
    }
    if (deliveryAddress.present) {
      map['delivery_address'] = Variable<String>(deliveryAddress.value);
    }
    if (deliverySlot.present) {
      map['delivery_slot'] = Variable<String>(deliverySlot.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<int>(serverUpdatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuotesCompanion(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('status: $status, ')
          ..write('totalRetail: $totalRetail, ')
          ..write('totalWholesale: $totalWholesale, ')
          ..write('customerName: $customerName, ')
          ..write('customerPhone: $customerPhone, ')
          ..write('deliveryAddress: $deliveryAddress, ')
          ..write('deliverySlot: $deliverySlot, ')
          ..write('tier: $tier, ')
          ..write('createdAt: $createdAt, ')
          ..write('serverId: $serverId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuoteItemsTable extends QuoteItems
    with TableInfo<$QuoteItemsTable, QuoteItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuoteItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _companyIdMeta = const VerificationMeta(
    'companyId',
  );
  @override
  late final GeneratedColumn<String> companyId = GeneratedColumn<String>(
    'company_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quoteIdMeta = const VerificationMeta(
    'quoteId',
  );
  @override
  late final GeneratedColumn<String> quoteId = GeneratedColumn<String>(
    'quote_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES quotes (id)',
    ),
  );
  static const VerificationMeta _productIdMeta = const VerificationMeta(
    'productId',
  );
  @override
  late final GeneratedColumn<String> productId = GeneratedColumn<String>(
    'product_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<int> qty = GeneratedColumn<int>(
    'qty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _priceSnapshotMeta = const VerificationMeta(
    'priceSnapshot',
  );
  @override
  late final GeneratedColumn<double> priceSnapshot = GeneratedColumn<double>(
    'price_snapshot',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
    'tier',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    companyId,
    quoteId,
    productId,
    qty,
    priceSnapshot,
    note,
    tier,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quote_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuoteItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('company_id')) {
      context.handle(
        _companyIdMeta,
        companyId.isAcceptableOrUnknown(data['company_id']!, _companyIdMeta),
      );
    } else if (isInserting) {
      context.missing(_companyIdMeta);
    }
    if (data.containsKey('quote_id')) {
      context.handle(
        _quoteIdMeta,
        quoteId.isAcceptableOrUnknown(data['quote_id']!, _quoteIdMeta),
      );
    } else if (isInserting) {
      context.missing(_quoteIdMeta);
    }
    if (data.containsKey('product_id')) {
      context.handle(
        _productIdMeta,
        productId.isAcceptableOrUnknown(data['product_id']!, _productIdMeta),
      );
    } else if (isInserting) {
      context.missing(_productIdMeta);
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    }
    if (data.containsKey('price_snapshot')) {
      context.handle(
        _priceSnapshotMeta,
        priceSnapshot.isAcceptableOrUnknown(
          data['price_snapshot']!,
          _priceSnapshotMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_priceSnapshotMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('tier')) {
      context.handle(
        _tierMeta,
        tier.isAcceptableOrUnknown(data['tier']!, _tierMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  QuoteItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuoteItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      companyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}company_id'],
      )!,
      quoteId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote_id'],
      )!,
      productId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}product_id'],
      )!,
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}qty'],
      )!,
      priceSnapshot: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price_snapshot'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      tier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier'],
      ),
    );
  }

  @override
  $QuoteItemsTable createAlias(String alias) {
    return $QuoteItemsTable(attachedDatabase, alias);
  }
}

class QuoteItem extends DataClass implements Insertable<QuoteItem> {
  final String id;
  final String companyId;
  final String quoteId;
  final String productId;
  final int qty;

  /// Unit price snapshot at add time (prices move; quotes don't).
  final double priceSnapshot;

  /// Optional per-line free-text note (T2a)  NULL when none. Additive mirror
  /// of server `quote_items.note` (20261006000005); the receipt PDF renders
  /// it under the line item.
  final String? note;

  /// E4-PERLINE: the line's resolved tier snapshot ('retail'|'wholesale')
  ///  additive mirror of server `quote_items.tier` (20261012090000).
  /// NULL = legacy row (pre-per-line; the presentation infers from the
  /// snapshot sum).
  final String? tier;
  const QuoteItem({
    required this.id,
    required this.companyId,
    required this.quoteId,
    required this.productId,
    required this.qty,
    required this.priceSnapshot,
    this.note,
    this.tier,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['company_id'] = Variable<String>(companyId);
    map['quote_id'] = Variable<String>(quoteId);
    map['product_id'] = Variable<String>(productId);
    map['qty'] = Variable<int>(qty);
    map['price_snapshot'] = Variable<double>(priceSnapshot);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || tier != null) {
      map['tier'] = Variable<String>(tier);
    }
    return map;
  }

  QuoteItemsCompanion toCompanion(bool nullToAbsent) {
    return QuoteItemsCompanion(
      id: Value(id),
      companyId: Value(companyId),
      quoteId: Value(quoteId),
      productId: Value(productId),
      qty: Value(qty),
      priceSnapshot: Value(priceSnapshot),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      tier: tier == null && nullToAbsent ? const Value.absent() : Value(tier),
    );
  }

  factory QuoteItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuoteItem(
      id: serializer.fromJson<String>(json['id']),
      companyId: serializer.fromJson<String>(json['companyId']),
      quoteId: serializer.fromJson<String>(json['quoteId']),
      productId: serializer.fromJson<String>(json['productId']),
      qty: serializer.fromJson<int>(json['qty']),
      priceSnapshot: serializer.fromJson<double>(json['priceSnapshot']),
      note: serializer.fromJson<String?>(json['note']),
      tier: serializer.fromJson<String?>(json['tier']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'companyId': serializer.toJson<String>(companyId),
      'quoteId': serializer.toJson<String>(quoteId),
      'productId': serializer.toJson<String>(productId),
      'qty': serializer.toJson<int>(qty),
      'priceSnapshot': serializer.toJson<double>(priceSnapshot),
      'note': serializer.toJson<String?>(note),
      'tier': serializer.toJson<String?>(tier),
    };
  }

  QuoteItem copyWith({
    String? id,
    String? companyId,
    String? quoteId,
    String? productId,
    int? qty,
    double? priceSnapshot,
    Value<String?> note = const Value.absent(),
    Value<String?> tier = const Value.absent(),
  }) => QuoteItem(
    id: id ?? this.id,
    companyId: companyId ?? this.companyId,
    quoteId: quoteId ?? this.quoteId,
    productId: productId ?? this.productId,
    qty: qty ?? this.qty,
    priceSnapshot: priceSnapshot ?? this.priceSnapshot,
    note: note.present ? note.value : this.note,
    tier: tier.present ? tier.value : this.tier,
  );
  QuoteItem copyWithCompanion(QuoteItemsCompanion data) {
    return QuoteItem(
      id: data.id.present ? data.id.value : this.id,
      companyId: data.companyId.present ? data.companyId.value : this.companyId,
      quoteId: data.quoteId.present ? data.quoteId.value : this.quoteId,
      productId: data.productId.present ? data.productId.value : this.productId,
      qty: data.qty.present ? data.qty.value : this.qty,
      priceSnapshot: data.priceSnapshot.present
          ? data.priceSnapshot.value
          : this.priceSnapshot,
      note: data.note.present ? data.note.value : this.note,
      tier: data.tier.present ? data.tier.value : this.tier,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuoteItem(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('quoteId: $quoteId, ')
          ..write('productId: $productId, ')
          ..write('qty: $qty, ')
          ..write('priceSnapshot: $priceSnapshot, ')
          ..write('note: $note, ')
          ..write('tier: $tier')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    companyId,
    quoteId,
    productId,
    qty,
    priceSnapshot,
    note,
    tier,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuoteItem &&
          other.id == this.id &&
          other.companyId == this.companyId &&
          other.quoteId == this.quoteId &&
          other.productId == this.productId &&
          other.qty == this.qty &&
          other.priceSnapshot == this.priceSnapshot &&
          other.note == this.note &&
          other.tier == this.tier);
}

class QuoteItemsCompanion extends UpdateCompanion<QuoteItem> {
  final Value<String> id;
  final Value<String> companyId;
  final Value<String> quoteId;
  final Value<String> productId;
  final Value<int> qty;
  final Value<double> priceSnapshot;
  final Value<String?> note;
  final Value<String?> tier;
  final Value<int> rowid;
  const QuoteItemsCompanion({
    this.id = const Value.absent(),
    this.companyId = const Value.absent(),
    this.quoteId = const Value.absent(),
    this.productId = const Value.absent(),
    this.qty = const Value.absent(),
    this.priceSnapshot = const Value.absent(),
    this.note = const Value.absent(),
    this.tier = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QuoteItemsCompanion.insert({
    required String id,
    required String companyId,
    required String quoteId,
    required String productId,
    this.qty = const Value.absent(),
    required double priceSnapshot,
    this.note = const Value.absent(),
    this.tier = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       companyId = Value(companyId),
       quoteId = Value(quoteId),
       productId = Value(productId),
       priceSnapshot = Value(priceSnapshot);
  static Insertable<QuoteItem> custom({
    Expression<String>? id,
    Expression<String>? companyId,
    Expression<String>? quoteId,
    Expression<String>? productId,
    Expression<int>? qty,
    Expression<double>? priceSnapshot,
    Expression<String>? note,
    Expression<String>? tier,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (companyId != null) 'company_id': companyId,
      if (quoteId != null) 'quote_id': quoteId,
      if (productId != null) 'product_id': productId,
      if (qty != null) 'qty': qty,
      if (priceSnapshot != null) 'price_snapshot': priceSnapshot,
      if (note != null) 'note': note,
      if (tier != null) 'tier': tier,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QuoteItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? companyId,
    Value<String>? quoteId,
    Value<String>? productId,
    Value<int>? qty,
    Value<double>? priceSnapshot,
    Value<String?>? note,
    Value<String?>? tier,
    Value<int>? rowid,
  }) {
    return QuoteItemsCompanion(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      quoteId: quoteId ?? this.quoteId,
      productId: productId ?? this.productId,
      qty: qty ?? this.qty,
      priceSnapshot: priceSnapshot ?? this.priceSnapshot,
      note: note ?? this.note,
      tier: tier ?? this.tier,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (companyId.present) {
      map['company_id'] = Variable<String>(companyId.value);
    }
    if (quoteId.present) {
      map['quote_id'] = Variable<String>(quoteId.value);
    }
    if (productId.present) {
      map['product_id'] = Variable<String>(productId.value);
    }
    if (qty.present) {
      map['qty'] = Variable<int>(qty.value);
    }
    if (priceSnapshot.present) {
      map['price_snapshot'] = Variable<double>(priceSnapshot.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuoteItemsCompanion(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('quoteId: $quoteId, ')
          ..write('productId: $productId, ')
          ..write('qty: $qty, ')
          ..write('priceSnapshot: $priceSnapshot, ')
          ..write('note: $note, ')
          ..write('tier: $tier, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CartDraftTable extends CartDraft
    with TableInfo<$CartDraftTable, CartDraftData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CartDraftTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _qtyMeta = const VerificationMeta('qty');
  @override
  late final GeneratedColumn<int> qty = GeneratedColumn<int>(
    'qty',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tierMeta = const VerificationMeta('tier');
  @override
  late final GeneratedColumn<String> tier = GeneratedColumn<String>(
    'tier',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [code, qty, note, tier];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cart_draft';
  @override
  VerificationContext validateIntegrity(
    Insertable<CartDraftData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('qty')) {
      context.handle(
        _qtyMeta,
        qty.isAcceptableOrUnknown(data['qty']!, _qtyMeta),
      );
    } else if (isInserting) {
      context.missing(_qtyMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('tier')) {
      context.handle(
        _tierMeta,
        tier.isAcceptableOrUnknown(data['tier']!, _tierMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {code};
  @override
  CartDraftData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CartDraftData(
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      qty: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}qty'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      tier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tier'],
      ),
    );
  }

  @override
  $CartDraftTable createAlias(String alias) {
    return $CartDraftTable(attachedDatabase, alias);
  }
}

class CartDraftData extends DataClass implements Insertable<CartDraftData> {
  /// Store code from aladawyshop.com (unique per tenant).
  final String code;
  final int qty;

  /// Optional per-line note (T2b)  additive mirror of [QuoteItems.note].
  /// NULL when none, so pre-T2b draft rows load unchanged.
  final String? note;

  /// Optional per-line tier (E4-PERLINE)  additive mirror of
  /// [QuoteItems.tier]. NULL = unstamped (pre-per-line rows load
  /// unchanged; pricing falls back to the strategy).
  final String? tier;
  const CartDraftData({
    required this.code,
    required this.qty,
    this.note,
    this.tier,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['code'] = Variable<String>(code);
    map['qty'] = Variable<int>(qty);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || tier != null) {
      map['tier'] = Variable<String>(tier);
    }
    return map;
  }

  CartDraftCompanion toCompanion(bool nullToAbsent) {
    return CartDraftCompanion(
      code: Value(code),
      qty: Value(qty),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      tier: tier == null && nullToAbsent ? const Value.absent() : Value(tier),
    );
  }

  factory CartDraftData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CartDraftData(
      code: serializer.fromJson<String>(json['code']),
      qty: serializer.fromJson<int>(json['qty']),
      note: serializer.fromJson<String?>(json['note']),
      tier: serializer.fromJson<String?>(json['tier']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'code': serializer.toJson<String>(code),
      'qty': serializer.toJson<int>(qty),
      'note': serializer.toJson<String?>(note),
      'tier': serializer.toJson<String?>(tier),
    };
  }

  CartDraftData copyWith({
    String? code,
    int? qty,
    Value<String?> note = const Value.absent(),
    Value<String?> tier = const Value.absent(),
  }) => CartDraftData(
    code: code ?? this.code,
    qty: qty ?? this.qty,
    note: note.present ? note.value : this.note,
    tier: tier.present ? tier.value : this.tier,
  );
  CartDraftData copyWithCompanion(CartDraftCompanion data) {
    return CartDraftData(
      code: data.code.present ? data.code.value : this.code,
      qty: data.qty.present ? data.qty.value : this.qty,
      note: data.note.present ? data.note.value : this.note,
      tier: data.tier.present ? data.tier.value : this.tier,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CartDraftData(')
          ..write('code: $code, ')
          ..write('qty: $qty, ')
          ..write('note: $note, ')
          ..write('tier: $tier')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(code, qty, note, tier);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CartDraftData &&
          other.code == this.code &&
          other.qty == this.qty &&
          other.note == this.note &&
          other.tier == this.tier);
}

class CartDraftCompanion extends UpdateCompanion<CartDraftData> {
  final Value<String> code;
  final Value<int> qty;
  final Value<String?> note;
  final Value<String?> tier;
  final Value<int> rowid;
  const CartDraftCompanion({
    this.code = const Value.absent(),
    this.qty = const Value.absent(),
    this.note = const Value.absent(),
    this.tier = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CartDraftCompanion.insert({
    required String code,
    required int qty,
    this.note = const Value.absent(),
    this.tier = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : code = Value(code),
       qty = Value(qty);
  static Insertable<CartDraftData> custom({
    Expression<String>? code,
    Expression<int>? qty,
    Expression<String>? note,
    Expression<String>? tier,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (code != null) 'code': code,
      if (qty != null) 'qty': qty,
      if (note != null) 'note': note,
      if (tier != null) 'tier': tier,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CartDraftCompanion copyWith({
    Value<String>? code,
    Value<int>? qty,
    Value<String?>? note,
    Value<String?>? tier,
    Value<int>? rowid,
  }) {
    return CartDraftCompanion(
      code: code ?? this.code,
      qty: qty ?? this.qty,
      note: note ?? this.note,
      tier: tier ?? this.tier,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (qty.present) {
      map['qty'] = Variable<int>(qty.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (tier.present) {
      map['tier'] = Variable<String>(tier.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CartDraftCompanion(')
          ..write('code: $code, ')
          ..write('qty: $qty, ')
          ..write('note: $note, ')
          ..write('tier: $tier, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QuoteDraftTable extends QuoteDraft
    with TableInfo<$QuoteDraftTable, QuoteDraftData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QuoteDraftTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _couponCodeMeta = const VerificationMeta(
    'couponCode',
  );
  @override
  late final GeneratedColumn<String> couponCode = GeneratedColumn<String>(
    'coupon_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deliveryAddressMeta = const VerificationMeta(
    'deliveryAddress',
  );
  @override
  late final GeneratedColumn<String> deliveryAddress = GeneratedColumn<String>(
    'delivery_address',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deliverySlotNoteMeta = const VerificationMeta(
    'deliverySlotNote',
  );
  @override
  late final GeneratedColumn<String> deliverySlotNote = GeneratedColumn<String>(
    'delivery_slot_note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customerNameMeta = const VerificationMeta(
    'customerName',
  );
  @override
  late final GeneratedColumn<String> customerName = GeneratedColumn<String>(
    'customer_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customerPhoneMeta = const VerificationMeta(
    'customerPhone',
  );
  @override
  late final GeneratedColumn<String> customerPhone = GeneratedColumn<String>(
    'customer_phone',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    couponCode,
    deliveryAddress,
    deliverySlotNote,
    customerName,
    customerPhone,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'quote_draft';
  @override
  VerificationContext validateIntegrity(
    Insertable<QuoteDraftData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('coupon_code')) {
      context.handle(
        _couponCodeMeta,
        couponCode.isAcceptableOrUnknown(data['coupon_code']!, _couponCodeMeta),
      );
    }
    if (data.containsKey('delivery_address')) {
      context.handle(
        _deliveryAddressMeta,
        deliveryAddress.isAcceptableOrUnknown(
          data['delivery_address']!,
          _deliveryAddressMeta,
        ),
      );
    }
    if (data.containsKey('delivery_slot_note')) {
      context.handle(
        _deliverySlotNoteMeta,
        deliverySlotNote.isAcceptableOrUnknown(
          data['delivery_slot_note']!,
          _deliverySlotNoteMeta,
        ),
      );
    }
    if (data.containsKey('customer_name')) {
      context.handle(
        _customerNameMeta,
        customerName.isAcceptableOrUnknown(
          data['customer_name']!,
          _customerNameMeta,
        ),
      );
    }
    if (data.containsKey('customer_phone')) {
      context.handle(
        _customerPhoneMeta,
        customerPhone.isAcceptableOrUnknown(
          data['customer_phone']!,
          _customerPhoneMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  QuoteDraftData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QuoteDraftData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      couponCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}coupon_code'],
      ),
      deliveryAddress: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_address'],
      ),
      deliverySlotNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}delivery_slot_note'],
      ),
      customerName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}customer_name'],
      ),
      customerPhone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}customer_phone'],
      ),
    );
  }

  @override
  $QuoteDraftTable createAlias(String alias) {
    return $QuoteDraftTable(attachedDatabase, alias);
  }
}

class QuoteDraftData extends DataClass implements Insertable<QuoteDraftData> {
  /// Pinned to 1  single-row table.
  final int id;
  final String? couponCode;
  final String? deliveryAddress;
  final String? deliverySlotNote;
  final String? customerName;
  final String? customerPhone;
  const QuoteDraftData({
    required this.id,
    this.couponCode,
    this.deliveryAddress,
    this.deliverySlotNote,
    this.customerName,
    this.customerPhone,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || couponCode != null) {
      map['coupon_code'] = Variable<String>(couponCode);
    }
    if (!nullToAbsent || deliveryAddress != null) {
      map['delivery_address'] = Variable<String>(deliveryAddress);
    }
    if (!nullToAbsent || deliverySlotNote != null) {
      map['delivery_slot_note'] = Variable<String>(deliverySlotNote);
    }
    if (!nullToAbsent || customerName != null) {
      map['customer_name'] = Variable<String>(customerName);
    }
    if (!nullToAbsent || customerPhone != null) {
      map['customer_phone'] = Variable<String>(customerPhone);
    }
    return map;
  }

  QuoteDraftCompanion toCompanion(bool nullToAbsent) {
    return QuoteDraftCompanion(
      id: Value(id),
      couponCode: couponCode == null && nullToAbsent
          ? const Value.absent()
          : Value(couponCode),
      deliveryAddress: deliveryAddress == null && nullToAbsent
          ? const Value.absent()
          : Value(deliveryAddress),
      deliverySlotNote: deliverySlotNote == null && nullToAbsent
          ? const Value.absent()
          : Value(deliverySlotNote),
      customerName: customerName == null && nullToAbsent
          ? const Value.absent()
          : Value(customerName),
      customerPhone: customerPhone == null && nullToAbsent
          ? const Value.absent()
          : Value(customerPhone),
    );
  }

  factory QuoteDraftData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QuoteDraftData(
      id: serializer.fromJson<int>(json['id']),
      couponCode: serializer.fromJson<String?>(json['couponCode']),
      deliveryAddress: serializer.fromJson<String?>(json['deliveryAddress']),
      deliverySlotNote: serializer.fromJson<String?>(json['deliverySlotNote']),
      customerName: serializer.fromJson<String?>(json['customerName']),
      customerPhone: serializer.fromJson<String?>(json['customerPhone']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'couponCode': serializer.toJson<String?>(couponCode),
      'deliveryAddress': serializer.toJson<String?>(deliveryAddress),
      'deliverySlotNote': serializer.toJson<String?>(deliverySlotNote),
      'customerName': serializer.toJson<String?>(customerName),
      'customerPhone': serializer.toJson<String?>(customerPhone),
    };
  }

  QuoteDraftData copyWith({
    int? id,
    Value<String?> couponCode = const Value.absent(),
    Value<String?> deliveryAddress = const Value.absent(),
    Value<String?> deliverySlotNote = const Value.absent(),
    Value<String?> customerName = const Value.absent(),
    Value<String?> customerPhone = const Value.absent(),
  }) => QuoteDraftData(
    id: id ?? this.id,
    couponCode: couponCode.present ? couponCode.value : this.couponCode,
    deliveryAddress: deliveryAddress.present
        ? deliveryAddress.value
        : this.deliveryAddress,
    deliverySlotNote: deliverySlotNote.present
        ? deliverySlotNote.value
        : this.deliverySlotNote,
    customerName: customerName.present ? customerName.value : this.customerName,
    customerPhone: customerPhone.present
        ? customerPhone.value
        : this.customerPhone,
  );
  QuoteDraftData copyWithCompanion(QuoteDraftCompanion data) {
    return QuoteDraftData(
      id: data.id.present ? data.id.value : this.id,
      couponCode: data.couponCode.present
          ? data.couponCode.value
          : this.couponCode,
      deliveryAddress: data.deliveryAddress.present
          ? data.deliveryAddress.value
          : this.deliveryAddress,
      deliverySlotNote: data.deliverySlotNote.present
          ? data.deliverySlotNote.value
          : this.deliverySlotNote,
      customerName: data.customerName.present
          ? data.customerName.value
          : this.customerName,
      customerPhone: data.customerPhone.present
          ? data.customerPhone.value
          : this.customerPhone,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QuoteDraftData(')
          ..write('id: $id, ')
          ..write('couponCode: $couponCode, ')
          ..write('deliveryAddress: $deliveryAddress, ')
          ..write('deliverySlotNote: $deliverySlotNote, ')
          ..write('customerName: $customerName, ')
          ..write('customerPhone: $customerPhone')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    couponCode,
    deliveryAddress,
    deliverySlotNote,
    customerName,
    customerPhone,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuoteDraftData &&
          other.id == this.id &&
          other.couponCode == this.couponCode &&
          other.deliveryAddress == this.deliveryAddress &&
          other.deliverySlotNote == this.deliverySlotNote &&
          other.customerName == this.customerName &&
          other.customerPhone == this.customerPhone);
}

class QuoteDraftCompanion extends UpdateCompanion<QuoteDraftData> {
  final Value<int> id;
  final Value<String?> couponCode;
  final Value<String?> deliveryAddress;
  final Value<String?> deliverySlotNote;
  final Value<String?> customerName;
  final Value<String?> customerPhone;
  const QuoteDraftCompanion({
    this.id = const Value.absent(),
    this.couponCode = const Value.absent(),
    this.deliveryAddress = const Value.absent(),
    this.deliverySlotNote = const Value.absent(),
    this.customerName = const Value.absent(),
    this.customerPhone = const Value.absent(),
  });
  QuoteDraftCompanion.insert({
    this.id = const Value.absent(),
    this.couponCode = const Value.absent(),
    this.deliveryAddress = const Value.absent(),
    this.deliverySlotNote = const Value.absent(),
    this.customerName = const Value.absent(),
    this.customerPhone = const Value.absent(),
  });
  static Insertable<QuoteDraftData> custom({
    Expression<int>? id,
    Expression<String>? couponCode,
    Expression<String>? deliveryAddress,
    Expression<String>? deliverySlotNote,
    Expression<String>? customerName,
    Expression<String>? customerPhone,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (couponCode != null) 'coupon_code': couponCode,
      if (deliveryAddress != null) 'delivery_address': deliveryAddress,
      if (deliverySlotNote != null) 'delivery_slot_note': deliverySlotNote,
      if (customerName != null) 'customer_name': customerName,
      if (customerPhone != null) 'customer_phone': customerPhone,
    });
  }

  QuoteDraftCompanion copyWith({
    Value<int>? id,
    Value<String?>? couponCode,
    Value<String?>? deliveryAddress,
    Value<String?>? deliverySlotNote,
    Value<String?>? customerName,
    Value<String?>? customerPhone,
  }) {
    return QuoteDraftCompanion(
      id: id ?? this.id,
      couponCode: couponCode ?? this.couponCode,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      deliverySlotNote: deliverySlotNote ?? this.deliverySlotNote,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (couponCode.present) {
      map['coupon_code'] = Variable<String>(couponCode.value);
    }
    if (deliveryAddress.present) {
      map['delivery_address'] = Variable<String>(deliveryAddress.value);
    }
    if (deliverySlotNote.present) {
      map['delivery_slot_note'] = Variable<String>(deliverySlotNote.value);
    }
    if (customerName.present) {
      map['customer_name'] = Variable<String>(customerName.value);
    }
    if (customerPhone.present) {
      map['customer_phone'] = Variable<String>(customerPhone.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QuoteDraftCompanion(')
          ..write('id: $id, ')
          ..write('couponCode: $couponCode, ')
          ..write('deliveryAddress: $deliveryAddress, ')
          ..write('deliverySlotNote: $deliverySlotNote, ')
          ..write('customerName: $customerName, ')
          ..write('customerPhone: $customerPhone')
          ..write(')'))
        .toString();
  }
}

class $NotificationsTable extends Notifications
    with TableInfo<$NotificationsTable, NotificationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotificationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _companyIdMeta = const VerificationMeta(
    'companyId',
  );
  @override
  late final GeneratedColumn<String> companyId = GeneratedColumn<String>(
    'company_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _readAtMeta = const VerificationMeta('readAt');
  @override
  late final GeneratedColumn<int> readAt = GeneratedColumn<int>(
    'read_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    companyId,
    userId,
    type,
    payload,
    readAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notifications';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotificationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('company_id')) {
      context.handle(
        _companyIdMeta,
        companyId.isAcceptableOrUnknown(data['company_id']!, _companyIdMeta),
      );
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    }
    if (data.containsKey('read_at')) {
      context.handle(
        _readAtMeta,
        readAt.isAcceptableOrUnknown(data['read_at']!, _readAtMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NotificationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotificationRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      companyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}company_id'],
      ),
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      readAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $NotificationsTable createAlias(String alias) {
    return $NotificationsTable(attachedDatabase, alias);
  }
}

class NotificationRow extends DataClass implements Insertable<NotificationRow> {
  /// Server uuid PK.
  final String id;
  final String? companyId;
  final String userId;

  /// 'quote_submitted' today  the string is the UI discriminator; no enum
  /// yet (mirrors the server's free-form type column).
  final String type;

  /// jsonb mirrored as TEXT (its JSON encoding; the server default '{}'
  /// rides along). The consumer decodes per [NotificationRow.payload].
  final String payload;

  /// Epoch-ms read receipt; NULL = unread (server bigint NULL).
  final int? readAt;

  /// Epoch-ms creation stamp (server bigint).
  final int createdAt;
  const NotificationRow({
    required this.id,
    this.companyId,
    required this.userId,
    required this.type,
    required this.payload,
    this.readAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || companyId != null) {
      map['company_id'] = Variable<String>(companyId);
    }
    map['user_id'] = Variable<String>(userId);
    map['type'] = Variable<String>(type);
    map['payload'] = Variable<String>(payload);
    if (!nullToAbsent || readAt != null) {
      map['read_at'] = Variable<int>(readAt);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  NotificationsCompanion toCompanion(bool nullToAbsent) {
    return NotificationsCompanion(
      id: Value(id),
      companyId: companyId == null && nullToAbsent
          ? const Value.absent()
          : Value(companyId),
      userId: Value(userId),
      type: Value(type),
      payload: Value(payload),
      readAt: readAt == null && nullToAbsent
          ? const Value.absent()
          : Value(readAt),
      createdAt: Value(createdAt),
    );
  }

  factory NotificationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotificationRow(
      id: serializer.fromJson<String>(json['id']),
      companyId: serializer.fromJson<String?>(json['companyId']),
      userId: serializer.fromJson<String>(json['userId']),
      type: serializer.fromJson<String>(json['type']),
      payload: serializer.fromJson<String>(json['payload']),
      readAt: serializer.fromJson<int?>(json['readAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'companyId': serializer.toJson<String?>(companyId),
      'userId': serializer.toJson<String>(userId),
      'type': serializer.toJson<String>(type),
      'payload': serializer.toJson<String>(payload),
      'readAt': serializer.toJson<int?>(readAt),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  NotificationRow copyWith({
    String? id,
    Value<String?> companyId = const Value.absent(),
    String? userId,
    String? type,
    String? payload,
    Value<int?> readAt = const Value.absent(),
    int? createdAt,
  }) => NotificationRow(
    id: id ?? this.id,
    companyId: companyId.present ? companyId.value : this.companyId,
    userId: userId ?? this.userId,
    type: type ?? this.type,
    payload: payload ?? this.payload,
    readAt: readAt.present ? readAt.value : this.readAt,
    createdAt: createdAt ?? this.createdAt,
  );
  NotificationRow copyWithCompanion(NotificationsCompanion data) {
    return NotificationRow(
      id: data.id.present ? data.id.value : this.id,
      companyId: data.companyId.present ? data.companyId.value : this.companyId,
      userId: data.userId.present ? data.userId.value : this.userId,
      type: data.type.present ? data.type.value : this.type,
      payload: data.payload.present ? data.payload.value : this.payload,
      readAt: data.readAt.present ? data.readAt.value : this.readAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NotificationRow(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('userId: $userId, ')
          ..write('type: $type, ')
          ..write('payload: $payload, ')
          ..write('readAt: $readAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, companyId, userId, type, payload, readAt, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotificationRow &&
          other.id == this.id &&
          other.companyId == this.companyId &&
          other.userId == this.userId &&
          other.type == this.type &&
          other.payload == this.payload &&
          other.readAt == this.readAt &&
          other.createdAt == this.createdAt);
}

class NotificationsCompanion extends UpdateCompanion<NotificationRow> {
  final Value<String> id;
  final Value<String?> companyId;
  final Value<String> userId;
  final Value<String> type;
  final Value<String> payload;
  final Value<int?> readAt;
  final Value<int> createdAt;
  final Value<int> rowid;
  const NotificationsCompanion({
    this.id = const Value.absent(),
    this.companyId = const Value.absent(),
    this.userId = const Value.absent(),
    this.type = const Value.absent(),
    this.payload = const Value.absent(),
    this.readAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotificationsCompanion.insert({
    required String id,
    this.companyId = const Value.absent(),
    required String userId,
    required String type,
    this.payload = const Value.absent(),
    this.readAt = const Value.absent(),
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       userId = Value(userId),
       type = Value(type),
       createdAt = Value(createdAt);
  static Insertable<NotificationRow> custom({
    Expression<String>? id,
    Expression<String>? companyId,
    Expression<String>? userId,
    Expression<String>? type,
    Expression<String>? payload,
    Expression<int>? readAt,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (companyId != null) 'company_id': companyId,
      if (userId != null) 'user_id': userId,
      if (type != null) 'type': type,
      if (payload != null) 'payload': payload,
      if (readAt != null) 'read_at': readAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotificationsCompanion copyWith({
    Value<String>? id,
    Value<String?>? companyId,
    Value<String>? userId,
    Value<String>? type,
    Value<String>? payload,
    Value<int?>? readAt,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return NotificationsCompanion(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      payload: payload ?? this.payload,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (companyId.present) {
      map['company_id'] = Variable<String>(companyId.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (readAt.present) {
      map['read_at'] = Variable<int>(readAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotificationsCompanion(')
          ..write('id: $id, ')
          ..write('companyId: $companyId, ')
          ..write('userId: $userId, ')
          ..write('type: $type, ')
          ..write('payload: $payload, ')
          ..write('readAt: $readAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ProductsTable products = $ProductsTable(this);
  late final $QuotesTable quotes = $QuotesTable(this);
  late final $QuoteItemsTable quoteItems = $QuoteItemsTable(this);
  late final $CartDraftTable cartDraft = $CartDraftTable(this);
  late final $QuoteDraftTable quoteDraft = $QuoteDraftTable(this);
  late final $NotificationsTable notifications = $NotificationsTable(this);
  late final Index productsCompanyIdx = Index(
    'products_company_idx',
    'CREATE INDEX products_company_idx ON products (company_id)',
  );
  late final Index productsCompanyServerIdx = Index(
    'products_company_server_idx',
    'CREATE INDEX products_company_server_idx ON products (company_id, server_id)',
  );
  late final Index quotesCompanyIdx = Index(
    'quotes_company_idx',
    'CREATE INDEX quotes_company_idx ON quotes (company_id)',
  );
  late final Index quotesCompanyServerIdx = Index(
    'quotes_company_server_idx',
    'CREATE INDEX quotes_company_server_idx ON quotes (company_id, server_id)',
  );
  late final Index quotesCompanyCreatedIdx = Index(
    'quotes_company_created_idx',
    'CREATE INDEX quotes_company_created_idx ON quotes (company_id, created_at)',
  );
  late final Index quoteItemsCompanyQuoteIdx = Index(
    'quote_items_company_quote_idx',
    'CREATE INDEX quote_items_company_quote_idx ON quote_items (company_id, quote_id)',
  );
  late final Index notificationsUserCreatedIdx = Index(
    'notifications_user_created_idx',
    'CREATE INDEX notifications_user_created_idx ON notifications (user_id, created_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    products,
    quotes,
    quoteItems,
    cartDraft,
    quoteDraft,
    notifications,
    productsCompanyIdx,
    productsCompanyServerIdx,
    quotesCompanyIdx,
    quotesCompanyServerIdx,
    quotesCompanyCreatedIdx,
    quoteItemsCompanyQuoteIdx,
    notificationsUserCreatedIdx,
  ];
}

typedef $$ProductsTableCreateCompanionBuilder =
    ProductsCompanion Function({
      required String id,
      required String companyId,
      required String code,
      required String nameAr,
      required String nameEn,
      required String category,
      Value<String?> categoryCode,
      required double retailPrice,
      Value<double?> wholesalePrice,
      required String unit,
      Value<String> imagePath,
      Value<bool> bestSeller,
      Value<String?> description,
      Value<int> minQty,
      Value<int> qtyMultiple,
      Value<bool> isNew,
      Value<String?> sourceUrl,
      Value<String?> optionsJson,
      Value<String?> serverId,
      Value<int?> serverUpdatedAt,
      Value<int?> deletedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });
typedef $$ProductsTableUpdateCompanionBuilder =
    ProductsCompanion Function({
      Value<String> id,
      Value<String> companyId,
      Value<String> code,
      Value<String> nameAr,
      Value<String> nameEn,
      Value<String> category,
      Value<String?> categoryCode,
      Value<double> retailPrice,
      Value<double?> wholesalePrice,
      Value<String> unit,
      Value<String> imagePath,
      Value<bool> bestSeller,
      Value<String?> description,
      Value<int> minQty,
      Value<int> qtyMultiple,
      Value<bool> isNew,
      Value<String?> sourceUrl,
      Value<String?> optionsJson,
      Value<String?> serverId,
      Value<int?> serverUpdatedAt,
      Value<int?> deletedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$ProductsTableFilterComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameEn => $composableBuilder(
    column: $table.nameEn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get categoryCode => $composableBuilder(
    column: $table.categoryCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get retailPrice => $composableBuilder(
    column: $table.retailPrice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get wholesalePrice => $composableBuilder(
    column: $table.wholesalePrice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imagePath => $composableBuilder(
    column: $table.imagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get bestSeller => $composableBuilder(
    column: $table.bestSeller,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minQty => $composableBuilder(
    column: $table.minQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get qtyMultiple => $composableBuilder(
    column: $table.qtyMultiple,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isNew => $composableBuilder(
    column: $table.isNew,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get optionsJson => $composableBuilder(
    column: $table.optionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProductsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameAr => $composableBuilder(
    column: $table.nameAr,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameEn => $composableBuilder(
    column: $table.nameEn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get categoryCode => $composableBuilder(
    column: $table.categoryCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get retailPrice => $composableBuilder(
    column: $table.retailPrice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get wholesalePrice => $composableBuilder(
    column: $table.wholesalePrice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imagePath => $composableBuilder(
    column: $table.imagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get bestSeller => $composableBuilder(
    column: $table.bestSeller,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minQty => $composableBuilder(
    column: $table.minQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get qtyMultiple => $composableBuilder(
    column: $table.qtyMultiple,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isNew => $composableBuilder(
    column: $table.isNew,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get optionsJson => $composableBuilder(
    column: $table.optionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProductsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get companyId =>
      $composableBuilder(column: $table.companyId, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get nameAr =>
      $composableBuilder(column: $table.nameAr, builder: (column) => column);

  GeneratedColumn<String> get nameEn =>
      $composableBuilder(column: $table.nameEn, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get categoryCode => $composableBuilder(
    column: $table.categoryCode,
    builder: (column) => column,
  );

  GeneratedColumn<double> get retailPrice => $composableBuilder(
    column: $table.retailPrice,
    builder: (column) => column,
  );

  GeneratedColumn<double> get wholesalePrice => $composableBuilder(
    column: $table.wholesalePrice,
    builder: (column) => column,
  );

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<String> get imagePath =>
      $composableBuilder(column: $table.imagePath, builder: (column) => column);

  GeneratedColumn<bool> get bestSeller => $composableBuilder(
    column: $table.bestSeller,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get minQty =>
      $composableBuilder(column: $table.minQty, builder: (column) => column);

  GeneratedColumn<int> get qtyMultiple => $composableBuilder(
    column: $table.qtyMultiple,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isNew =>
      $composableBuilder(column: $table.isNew, builder: (column) => column);

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get optionsJson => $composableBuilder(
    column: $table.optionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<int> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProductsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProductsTable,
          Product,
          $$ProductsTableFilterComposer,
          $$ProductsTableOrderingComposer,
          $$ProductsTableAnnotationComposer,
          $$ProductsTableCreateCompanionBuilder,
          $$ProductsTableUpdateCompanionBuilder,
          (Product, BaseReferences<_$AppDatabase, $ProductsTable, Product>),
          Product,
          PrefetchHooks Function()
        > {
  $$ProductsTableTableManager(_$AppDatabase db, $ProductsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> companyId = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> nameAr = const Value.absent(),
                Value<String> nameEn = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String?> categoryCode = const Value.absent(),
                Value<double> retailPrice = const Value.absent(),
                Value<double?> wholesalePrice = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<String> imagePath = const Value.absent(),
                Value<bool> bestSeller = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> minQty = const Value.absent(),
                Value<int> qtyMultiple = const Value.absent(),
                Value<bool> isNew = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<String?> optionsJson = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<int?> serverUpdatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProductsCompanion(
                id: id,
                companyId: companyId,
                code: code,
                nameAr: nameAr,
                nameEn: nameEn,
                category: category,
                categoryCode: categoryCode,
                retailPrice: retailPrice,
                wholesalePrice: wholesalePrice,
                unit: unit,
                imagePath: imagePath,
                bestSeller: bestSeller,
                description: description,
                minQty: minQty,
                qtyMultiple: qtyMultiple,
                isNew: isNew,
                sourceUrl: sourceUrl,
                optionsJson: optionsJson,
                serverId: serverId,
                serverUpdatedAt: serverUpdatedAt,
                deletedAt: deletedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String companyId,
                required String code,
                required String nameAr,
                required String nameEn,
                required String category,
                Value<String?> categoryCode = const Value.absent(),
                required double retailPrice,
                Value<double?> wholesalePrice = const Value.absent(),
                required String unit,
                Value<String> imagePath = const Value.absent(),
                Value<bool> bestSeller = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<int> minQty = const Value.absent(),
                Value<int> qtyMultiple = const Value.absent(),
                Value<bool> isNew = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<String?> optionsJson = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<int?> serverUpdatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProductsCompanion.insert(
                id: id,
                companyId: companyId,
                code: code,
                nameAr: nameAr,
                nameEn: nameEn,
                category: category,
                categoryCode: categoryCode,
                retailPrice: retailPrice,
                wholesalePrice: wholesalePrice,
                unit: unit,
                imagePath: imagePath,
                bestSeller: bestSeller,
                description: description,
                minQty: minQty,
                qtyMultiple: qtyMultiple,
                isNew: isNew,
                sourceUrl: sourceUrl,
                optionsJson: optionsJson,
                serverId: serverId,
                serverUpdatedAt: serverUpdatedAt,
                deletedAt: deletedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProductsTable, Product>(table),
                  BaseReferences<_$AppDatabase, $ProductsTable, Product>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProductsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProductsTable,
      Product,
      $$ProductsTableFilterComposer,
      $$ProductsTableOrderingComposer,
      $$ProductsTableAnnotationComposer,
      $$ProductsTableCreateCompanionBuilder,
      $$ProductsTableUpdateCompanionBuilder,
      (Product, BaseReferences<_$AppDatabase, $ProductsTable, Product>),
      Product,
      PrefetchHooks Function()
    >;
typedef $$QuotesTableCreateCompanionBuilder =
    QuotesCompanion Function({
      required String id,
      required String companyId,
      Value<String> status,
      Value<double> totalRetail,
      Value<double> totalWholesale,
      Value<String?> customerName,
      Value<String?> customerPhone,
      Value<String?> deliveryAddress,
      Value<String?> deliverySlot,
      Value<String?> tier,
      required int createdAt,
      Value<String?> serverId,
      Value<int?> serverUpdatedAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$QuotesTableUpdateCompanionBuilder =
    QuotesCompanion Function({
      Value<String> id,
      Value<String> companyId,
      Value<String> status,
      Value<double> totalRetail,
      Value<double> totalWholesale,
      Value<String?> customerName,
      Value<String?> customerPhone,
      Value<String?> deliveryAddress,
      Value<String?> deliverySlot,
      Value<String?> tier,
      Value<int> createdAt,
      Value<String?> serverId,
      Value<int?> serverUpdatedAt,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

final class $$QuotesTableReferences
    extends BaseReferences<_$AppDatabase, $QuotesTable, Quote> {
  $$QuotesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$QuoteItemsTable, List<QuoteItem>>
  _quoteItemsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.quoteItems,
    aliasName: 'quotes__id__quote_items__quote_id',
  );

  $$QuoteItemsTableProcessedTableManager get quoteItemsRefs {
    final manager = $$QuoteItemsTableTableManager(
      $_db,
      $_db.quoteItems,
    ).filter((f) => f.quoteId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_quoteItemsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$QuotesTableFilterComposer
    extends Composer<_$AppDatabase, $QuotesTable> {
  $$QuotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalRetail => $composableBuilder(
    column: $table.totalRetail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get totalWholesale => $composableBuilder(
    column: $table.totalWholesale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customerName => $composableBuilder(
    column: $table.customerName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customerPhone => $composableBuilder(
    column: $table.customerPhone,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliveryAddress => $composableBuilder(
    column: $table.deliveryAddress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliverySlot => $composableBuilder(
    column: $table.deliverySlot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> quoteItemsRefs(
    Expression<bool> Function($$QuoteItemsTableFilterComposer f) f,
  ) {
    final $$QuoteItemsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.quoteItems,
      getReferencedColumn: (t) => t.quoteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuoteItemsTableFilterComposer(
            $db: $db,
            $table: $db.quoteItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$QuotesTableOrderingComposer
    extends Composer<_$AppDatabase, $QuotesTable> {
  $$QuotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalRetail => $composableBuilder(
    column: $table.totalRetail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get totalWholesale => $composableBuilder(
    column: $table.totalWholesale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customerName => $composableBuilder(
    column: $table.customerName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customerPhone => $composableBuilder(
    column: $table.customerPhone,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliveryAddress => $composableBuilder(
    column: $table.deliveryAddress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliverySlot => $composableBuilder(
    column: $table.deliverySlot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuotesTable> {
  $$QuotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get companyId =>
      $composableBuilder(column: $table.companyId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get totalRetail => $composableBuilder(
    column: $table.totalRetail,
    builder: (column) => column,
  );

  GeneratedColumn<double> get totalWholesale => $composableBuilder(
    column: $table.totalWholesale,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customerName => $composableBuilder(
    column: $table.customerName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customerPhone => $composableBuilder(
    column: $table.customerPhone,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deliveryAddress => $composableBuilder(
    column: $table.deliveryAddress,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deliverySlot => $composableBuilder(
    column: $table.deliverySlot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<int> get serverUpdatedAt => $composableBuilder(
    column: $table.serverUpdatedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  Expression<T> quoteItemsRefs<T extends Object>(
    Expression<T> Function($$QuoteItemsTableAnnotationComposer a) f,
  ) {
    final $$QuoteItemsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.quoteItems,
      getReferencedColumn: (t) => t.quoteId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuoteItemsTableAnnotationComposer(
            $db: $db,
            $table: $db.quoteItems,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$QuotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuotesTable,
          Quote,
          $$QuotesTableFilterComposer,
          $$QuotesTableOrderingComposer,
          $$QuotesTableAnnotationComposer,
          $$QuotesTableCreateCompanionBuilder,
          $$QuotesTableUpdateCompanionBuilder,
          (Quote, $$QuotesTableReferences),
          Quote,
          PrefetchHooks Function({bool quoteItemsRefs})
        > {
  $$QuotesTableTableManager(_$AppDatabase db, $QuotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> companyId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<double> totalRetail = const Value.absent(),
                Value<double> totalWholesale = const Value.absent(),
                Value<String?> customerName = const Value.absent(),
                Value<String?> customerPhone = const Value.absent(),
                Value<String?> deliveryAddress = const Value.absent(),
                Value<String?> deliverySlot = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<String?> serverId = const Value.absent(),
                Value<int?> serverUpdatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuotesCompanion(
                id: id,
                companyId: companyId,
                status: status,
                totalRetail: totalRetail,
                totalWholesale: totalWholesale,
                customerName: customerName,
                customerPhone: customerPhone,
                deliveryAddress: deliveryAddress,
                deliverySlot: deliverySlot,
                tier: tier,
                createdAt: createdAt,
                serverId: serverId,
                serverUpdatedAt: serverUpdatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String companyId,
                Value<String> status = const Value.absent(),
                Value<double> totalRetail = const Value.absent(),
                Value<double> totalWholesale = const Value.absent(),
                Value<String?> customerName = const Value.absent(),
                Value<String?> customerPhone = const Value.absent(),
                Value<String?> deliveryAddress = const Value.absent(),
                Value<String?> deliverySlot = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                required int createdAt,
                Value<String?> serverId = const Value.absent(),
                Value<int?> serverUpdatedAt = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuotesCompanion.insert(
                id: id,
                companyId: companyId,
                status: status,
                totalRetail: totalRetail,
                totalWholesale: totalWholesale,
                customerName: customerName,
                customerPhone: customerPhone,
                deliveryAddress: deliveryAddress,
                deliverySlot: deliverySlot,
                tier: tier,
                createdAt: createdAt,
                serverId: serverId,
                serverUpdatedAt: serverUpdatedAt,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuotesTable, Quote>(table),
                  $$QuotesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({quoteItemsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (quoteItemsRefs) db.quoteItems],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (quoteItemsRefs)
                    await $_getPrefetchedData<Quote, $QuotesTable, QuoteItem>(
                      currentTable: table,
                      referencedTable: $$QuotesTableReferences
                          ._quoteItemsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$QuotesTableReferences(db, table, p0).quoteItemsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.quoteId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$QuotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuotesTable,
      Quote,
      $$QuotesTableFilterComposer,
      $$QuotesTableOrderingComposer,
      $$QuotesTableAnnotationComposer,
      $$QuotesTableCreateCompanionBuilder,
      $$QuotesTableUpdateCompanionBuilder,
      (Quote, $$QuotesTableReferences),
      Quote,
      PrefetchHooks Function({bool quoteItemsRefs})
    >;
typedef $$QuoteItemsTableCreateCompanionBuilder =
    QuoteItemsCompanion Function({
      required String id,
      required String companyId,
      required String quoteId,
      required String productId,
      Value<int> qty,
      required double priceSnapshot,
      Value<String?> note,
      Value<String?> tier,
      Value<int> rowid,
    });
typedef $$QuoteItemsTableUpdateCompanionBuilder =
    QuoteItemsCompanion Function({
      Value<String> id,
      Value<String> companyId,
      Value<String> quoteId,
      Value<String> productId,
      Value<int> qty,
      Value<double> priceSnapshot,
      Value<String?> note,
      Value<String?> tier,
      Value<int> rowid,
    });

final class $$QuoteItemsTableReferences
    extends BaseReferences<_$AppDatabase, $QuoteItemsTable, QuoteItem> {
  $$QuoteItemsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $QuotesTable _quoteIdTable(_$AppDatabase db) =>
      db.quotes.createAlias('quote_items__quote_id__quotes__id');

  $$QuotesTableProcessedTableManager get quoteId {
    final $_column = $_itemColumn<String>('quote_id')!;

    final manager = $$QuotesTableTableManager(
      $_db,
      $_db.quotes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_quoteIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$QuoteItemsTableFilterComposer
    extends Composer<_$AppDatabase, $QuoteItemsTable> {
  $$QuoteItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get productId => $composableBuilder(
    column: $table.productId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get priceSnapshot => $composableBuilder(
    column: $table.priceSnapshot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnFilters(column),
  );

  $$QuotesTableFilterComposer get quoteId {
    final $$QuotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteId,
      referencedTable: $db.quotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuotesTableFilterComposer(
            $db: $db,
            $table: $db.quotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuoteItemsTableOrderingComposer
    extends Composer<_$AppDatabase, $QuoteItemsTable> {
  $$QuoteItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get productId => $composableBuilder(
    column: $table.productId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get priceSnapshot => $composableBuilder(
    column: $table.priceSnapshot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnOrderings(column),
  );

  $$QuotesTableOrderingComposer get quoteId {
    final $$QuotesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteId,
      referencedTable: $db.quotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuotesTableOrderingComposer(
            $db: $db,
            $table: $db.quotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuoteItemsTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuoteItemsTable> {
  $$QuoteItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get companyId =>
      $composableBuilder(column: $table.companyId, builder: (column) => column);

  GeneratedColumn<String> get productId =>
      $composableBuilder(column: $table.productId, builder: (column) => column);

  GeneratedColumn<int> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<double> get priceSnapshot => $composableBuilder(
    column: $table.priceSnapshot,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);

  $$QuotesTableAnnotationComposer get quoteId {
    final $$QuotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.quoteId,
      referencedTable: $db.quotes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$QuotesTableAnnotationComposer(
            $db: $db,
            $table: $db.quotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$QuoteItemsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuoteItemsTable,
          QuoteItem,
          $$QuoteItemsTableFilterComposer,
          $$QuoteItemsTableOrderingComposer,
          $$QuoteItemsTableAnnotationComposer,
          $$QuoteItemsTableCreateCompanionBuilder,
          $$QuoteItemsTableUpdateCompanionBuilder,
          (QuoteItem, $$QuoteItemsTableReferences),
          QuoteItem,
          PrefetchHooks Function({bool quoteId})
        > {
  $$QuoteItemsTableTableManager(_$AppDatabase db, $QuoteItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuoteItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuoteItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuoteItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> companyId = const Value.absent(),
                Value<String> quoteId = const Value.absent(),
                Value<String> productId = const Value.absent(),
                Value<int> qty = const Value.absent(),
                Value<double> priceSnapshot = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuoteItemsCompanion(
                id: id,
                companyId: companyId,
                quoteId: quoteId,
                productId: productId,
                qty: qty,
                priceSnapshot: priceSnapshot,
                note: note,
                tier: tier,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String companyId,
                required String quoteId,
                required String productId,
                Value<int> qty = const Value.absent(),
                required double priceSnapshot,
                Value<String?> note = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QuoteItemsCompanion.insert(
                id: id,
                companyId: companyId,
                quoteId: quoteId,
                productId: productId,
                qty: qty,
                priceSnapshot: priceSnapshot,
                note: note,
                tier: tier,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuoteItemsTable, QuoteItem>(table),
                  $$QuoteItemsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({quoteId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (quoteId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.quoteId,
                                referencedTable: $$QuoteItemsTableReferences
                                    ._quoteIdTable(db),
                                referencedColumn: $$QuoteItemsTableReferences
                                    ._quoteIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$QuoteItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuoteItemsTable,
      QuoteItem,
      $$QuoteItemsTableFilterComposer,
      $$QuoteItemsTableOrderingComposer,
      $$QuoteItemsTableAnnotationComposer,
      $$QuoteItemsTableCreateCompanionBuilder,
      $$QuoteItemsTableUpdateCompanionBuilder,
      (QuoteItem, $$QuoteItemsTableReferences),
      QuoteItem,
      PrefetchHooks Function({bool quoteId})
    >;
typedef $$CartDraftTableCreateCompanionBuilder =
    CartDraftCompanion Function({
      required String code,
      required int qty,
      Value<String?> note,
      Value<String?> tier,
      Value<int> rowid,
    });
typedef $$CartDraftTableUpdateCompanionBuilder =
    CartDraftCompanion Function({
      Value<String> code,
      Value<int> qty,
      Value<String?> note,
      Value<String?> tier,
      Value<int> rowid,
    });

class $$CartDraftTableFilterComposer
    extends Composer<_$AppDatabase, $CartDraftTable> {
  $$CartDraftTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CartDraftTableOrderingComposer
    extends Composer<_$AppDatabase, $CartDraftTable> {
  $$CartDraftTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get qty => $composableBuilder(
    column: $table.qty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tier => $composableBuilder(
    column: $table.tier,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CartDraftTableAnnotationComposer
    extends Composer<_$AppDatabase, $CartDraftTable> {
  $$CartDraftTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<int> get qty =>
      $composableBuilder(column: $table.qty, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get tier =>
      $composableBuilder(column: $table.tier, builder: (column) => column);
}

class $$CartDraftTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CartDraftTable,
          CartDraftData,
          $$CartDraftTableFilterComposer,
          $$CartDraftTableOrderingComposer,
          $$CartDraftTableAnnotationComposer,
          $$CartDraftTableCreateCompanionBuilder,
          $$CartDraftTableUpdateCompanionBuilder,
          (
            CartDraftData,
            BaseReferences<_$AppDatabase, $CartDraftTable, CartDraftData>,
          ),
          CartDraftData,
          PrefetchHooks Function()
        > {
  $$CartDraftTableTableManager(_$AppDatabase db, $CartDraftTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CartDraftTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CartDraftTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CartDraftTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> code = const Value.absent(),
                Value<int> qty = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CartDraftCompanion(
                code: code,
                qty: qty,
                note: note,
                tier: tier,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String code,
                required int qty,
                Value<String?> note = const Value.absent(),
                Value<String?> tier = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CartDraftCompanion.insert(
                code: code,
                qty: qty,
                note: note,
                tier: tier,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CartDraftTable, CartDraftData>(table),
                  BaseReferences<_$AppDatabase, $CartDraftTable, CartDraftData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CartDraftTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CartDraftTable,
      CartDraftData,
      $$CartDraftTableFilterComposer,
      $$CartDraftTableOrderingComposer,
      $$CartDraftTableAnnotationComposer,
      $$CartDraftTableCreateCompanionBuilder,
      $$CartDraftTableUpdateCompanionBuilder,
      (
        CartDraftData,
        BaseReferences<_$AppDatabase, $CartDraftTable, CartDraftData>,
      ),
      CartDraftData,
      PrefetchHooks Function()
    >;
typedef $$QuoteDraftTableCreateCompanionBuilder =
    QuoteDraftCompanion Function({
      Value<int> id,
      Value<String?> couponCode,
      Value<String?> deliveryAddress,
      Value<String?> deliverySlotNote,
      Value<String?> customerName,
      Value<String?> customerPhone,
    });
typedef $$QuoteDraftTableUpdateCompanionBuilder =
    QuoteDraftCompanion Function({
      Value<int> id,
      Value<String?> couponCode,
      Value<String?> deliveryAddress,
      Value<String?> deliverySlotNote,
      Value<String?> customerName,
      Value<String?> customerPhone,
    });

class $$QuoteDraftTableFilterComposer
    extends Composer<_$AppDatabase, $QuoteDraftTable> {
  $$QuoteDraftTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get couponCode => $composableBuilder(
    column: $table.couponCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliveryAddress => $composableBuilder(
    column: $table.deliveryAddress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deliverySlotNote => $composableBuilder(
    column: $table.deliverySlotNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customerName => $composableBuilder(
    column: $table.customerName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customerPhone => $composableBuilder(
    column: $table.customerPhone,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QuoteDraftTableOrderingComposer
    extends Composer<_$AppDatabase, $QuoteDraftTable> {
  $$QuoteDraftTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get couponCode => $composableBuilder(
    column: $table.couponCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliveryAddress => $composableBuilder(
    column: $table.deliveryAddress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deliverySlotNote => $composableBuilder(
    column: $table.deliverySlotNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customerName => $composableBuilder(
    column: $table.customerName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customerPhone => $composableBuilder(
    column: $table.customerPhone,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QuoteDraftTableAnnotationComposer
    extends Composer<_$AppDatabase, $QuoteDraftTable> {
  $$QuoteDraftTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get couponCode => $composableBuilder(
    column: $table.couponCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deliveryAddress => $composableBuilder(
    column: $table.deliveryAddress,
    builder: (column) => column,
  );

  GeneratedColumn<String> get deliverySlotNote => $composableBuilder(
    column: $table.deliverySlotNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customerName => $composableBuilder(
    column: $table.customerName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get customerPhone => $composableBuilder(
    column: $table.customerPhone,
    builder: (column) => column,
  );
}

class $$QuoteDraftTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $QuoteDraftTable,
          QuoteDraftData,
          $$QuoteDraftTableFilterComposer,
          $$QuoteDraftTableOrderingComposer,
          $$QuoteDraftTableAnnotationComposer,
          $$QuoteDraftTableCreateCompanionBuilder,
          $$QuoteDraftTableUpdateCompanionBuilder,
          (
            QuoteDraftData,
            BaseReferences<_$AppDatabase, $QuoteDraftTable, QuoteDraftData>,
          ),
          QuoteDraftData,
          PrefetchHooks Function()
        > {
  $$QuoteDraftTableTableManager(_$AppDatabase db, $QuoteDraftTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QuoteDraftTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QuoteDraftTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QuoteDraftTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> couponCode = const Value.absent(),
                Value<String?> deliveryAddress = const Value.absent(),
                Value<String?> deliverySlotNote = const Value.absent(),
                Value<String?> customerName = const Value.absent(),
                Value<String?> customerPhone = const Value.absent(),
              }) => QuoteDraftCompanion(
                id: id,
                couponCode: couponCode,
                deliveryAddress: deliveryAddress,
                deliverySlotNote: deliverySlotNote,
                customerName: customerName,
                customerPhone: customerPhone,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> couponCode = const Value.absent(),
                Value<String?> deliveryAddress = const Value.absent(),
                Value<String?> deliverySlotNote = const Value.absent(),
                Value<String?> customerName = const Value.absent(),
                Value<String?> customerPhone = const Value.absent(),
              }) => QuoteDraftCompanion.insert(
                id: id,
                couponCode: couponCode,
                deliveryAddress: deliveryAddress,
                deliverySlotNote: deliverySlotNote,
                customerName: customerName,
                customerPhone: customerPhone,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QuoteDraftTable, QuoteDraftData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $QuoteDraftTable,
                    QuoteDraftData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QuoteDraftTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $QuoteDraftTable,
      QuoteDraftData,
      $$QuoteDraftTableFilterComposer,
      $$QuoteDraftTableOrderingComposer,
      $$QuoteDraftTableAnnotationComposer,
      $$QuoteDraftTableCreateCompanionBuilder,
      $$QuoteDraftTableUpdateCompanionBuilder,
      (
        QuoteDraftData,
        BaseReferences<_$AppDatabase, $QuoteDraftTable, QuoteDraftData>,
      ),
      QuoteDraftData,
      PrefetchHooks Function()
    >;
typedef $$NotificationsTableCreateCompanionBuilder =
    NotificationsCompanion Function({
      required String id,
      Value<String?> companyId,
      required String userId,
      required String type,
      Value<String> payload,
      Value<int?> readAt,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$NotificationsTableUpdateCompanionBuilder =
    NotificationsCompanion Function({
      Value<String> id,
      Value<String?> companyId,
      Value<String> userId,
      Value<String> type,
      Value<String> payload,
      Value<int?> readAt,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$NotificationsTableFilterComposer
    extends Composer<_$AppDatabase, $NotificationsTable> {
  $$NotificationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readAt => $composableBuilder(
    column: $table.readAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotificationsTableOrderingComposer
    extends Composer<_$AppDatabase, $NotificationsTable> {
  $$NotificationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get companyId => $composableBuilder(
    column: $table.companyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readAt => $composableBuilder(
    column: $table.readAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotificationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotificationsTable> {
  $$NotificationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get companyId =>
      $composableBuilder(column: $table.companyId, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get readAt =>
      $composableBuilder(column: $table.readAt, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$NotificationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotificationsTable,
          NotificationRow,
          $$NotificationsTableFilterComposer,
          $$NotificationsTableOrderingComposer,
          $$NotificationsTableAnnotationComposer,
          $$NotificationsTableCreateCompanionBuilder,
          $$NotificationsTableUpdateCompanionBuilder,
          (
            NotificationRow,
            BaseReferences<_$AppDatabase, $NotificationsTable, NotificationRow>,
          ),
          NotificationRow,
          PrefetchHooks Function()
        > {
  $$NotificationsTableTableManager(_$AppDatabase db, $NotificationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotificationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotificationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotificationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> companyId = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int?> readAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotificationsCompanion(
                id: id,
                companyId: companyId,
                userId: userId,
                type: type,
                payload: payload,
                readAt: readAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> companyId = const Value.absent(),
                required String userId,
                required String type,
                Value<String> payload = const Value.absent(),
                Value<int?> readAt = const Value.absent(),
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => NotificationsCompanion.insert(
                id: id,
                companyId: companyId,
                userId: userId,
                type: type,
                payload: payload,
                readAt: readAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NotificationsTable, NotificationRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $NotificationsTable,
                    NotificationRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotificationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotificationsTable,
      NotificationRow,
      $$NotificationsTableFilterComposer,
      $$NotificationsTableOrderingComposer,
      $$NotificationsTableAnnotationComposer,
      $$NotificationsTableCreateCompanionBuilder,
      $$NotificationsTableUpdateCompanionBuilder,
      (
        NotificationRow,
        BaseReferences<_$AppDatabase, $NotificationsTable, NotificationRow>,
      ),
      NotificationRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ProductsTableTableManager get products =>
      $$ProductsTableTableManager(_db, _db.products);
  $$QuotesTableTableManager get quotes =>
      $$QuotesTableTableManager(_db, _db.quotes);
  $$QuoteItemsTableTableManager get quoteItems =>
      $$QuoteItemsTableTableManager(_db, _db.quoteItems);
  $$CartDraftTableTableManager get cartDraft =>
      $$CartDraftTableTableManager(_db, _db.cartDraft);
  $$QuoteDraftTableTableManager get quoteDraft =>
      $$QuoteDraftTableTableManager(_db, _db.quoteDraft);
  $$NotificationsTableTableManager get notifications =>
      $$NotificationsTableTableManager(_db, _db.notifications);
}
