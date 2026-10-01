import 'package:share_plus/share_plus.dart';

/// Shares a product as plain text: name + its deep link. The deep-link
/// form is `adawy://app/product/...` (host 'app' carries the scheme, the
/// path matches the in-app GoRouter routes 1:1) — the QR screen (G5)
/// renders the exact same links.
Future<void> shareProduct(
  String companyId,
  String slug,
  String name,
) async {
  final link = 'adawy://app/product/$companyId/$slug';
  await SharePlus.instance.share(ShareParams(text: '$name\n$link'));
}
