import 'package:share_plus/share_plus.dart';

/// Shares a product as plain text: name, optional price line, optional
/// availability line, then its deep link (R1 — the adawy:// line STAYS:
/// owner ruling KEEP). The deep-link form is `adawy://app/product/...`
/// (host 'app' carries the scheme, the path matches the in-app GoRouter
/// routes 1:1) — the QR screen (G5) renders the exact same links.
Future<void> shareProduct(
  String companyId,
  String slug,
  String name, {
  String? price,
  String? availability,
}) async {
  final link = 'adawy://app/product/$companyId/$slug';
  final text = [
    name,
    ?price,
    ?availability,
    link,
  ].join('\n');
  await SharePlus.instance.share(ShareParams(text: text));
}
