import 'package:shop_app/data/database/app_database.dart';

/// Pricing strategy (mirrors aladawyshop.com: same store code, two tiers).
/// Pure functions over the loaded rows — switching tiers never reloads.
abstract class PriceStrategy {
  double price(Product p);
}

class RetailStrategy implements PriceStrategy {
  @override
  double price(Product p) => p.retailPrice;
}

class WholesaleStrategy implements PriceStrategy {
  @override
  double price(Product p) => p.wholesalePrice ?? p.retailPrice;
}
