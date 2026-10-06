import 'package:flutter/material.dart';

/// Product image with an offline-first fallback chain — ONE copy for the
/// monorepo (replaces the pack_app widget + two inline copies in shop_app).
///
/// Resolution order for [imageUrl]:
/// 1. Bundled asset — a non-network path is used directly; an http(s) URL
///    is first looked up in [assetPrefixes] (pack's URL→asset table; shop
///    passes none because it already holds asset paths).
/// 2. Network (`Image.network`) — cold fallback for unbundled URLs, or
///    when a mapped asset fails to load.
/// 3. [errorWidget] (else [fallback]) — never raw exceptions, no `$e`.
///
/// Decode size: explicit [cacheWidth]/[cacheHeight] win (shop cards pass a
/// fixed 300 — the bundled webp is 600px); otherwise derived from
/// width/height × devicePixelRatio, exactly like the old copies did.
/// No new deps: plain [Image] only (the network leg is a cold fallback —
/// the hot grid paths are all bundled assets).
class AdawyProductImage extends StatelessWidget {
  final String imageUrl;

  /// URL-prefix → asset-dir table, e.g. pack's
  /// `{'https://aladawypack.com/.../products/': 'assets/pack/products/'}`.
  final Map<String, String> assetPrefixes;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;

  /// Same surface as the old copies so call sites swap by renaming the
  /// class: the URL rides second, the cause third (ignored by most).
  final Widget Function(BuildContext, String, dynamic)? errorWidget;
  final Widget Function(BuildContext, String)? placeholder;

  /// Last resort when [errorWidget] is null. Defaults to a
  /// colorScheme-driven icon (no text → no l10n needed).
  final Widget? fallback;

  const AdawyProductImage({
    super.key,
    required this.imageUrl,
    this.assetPrefixes = const {},
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.errorWidget,
    this.placeholder,
    this.fallback,
  });

  /// Maps a known site URL to its bundled asset path, or null when the URL
  /// isn't part of the bundle (network fallback applies).
  static String? assetPathFor(
    String url, [
    Map<String, String> prefixes = const {},
  ]) {
    for (final entry in prefixes.entries) {
      if (url.startsWith(entry.key) && url.endsWith('.webp')) {
        return '${entry.value}${url.substring(entry.key.length)}';
      }
    }
    return null;
  }

  /// ImageProvider variant (CircleAvatar backgrounds and friends).
  /// Optional [cacheWidth] = decode-at-size budget for the asset leg
  /// (PERF1 P-9); null keeps the full-res decode (current behavior).
  static ImageProvider providerFor(
    String url, [
    Map<String, String> prefixes = const {},
    int? cacheWidth,
  ]) {
    final asset = url.startsWith('http') ? assetPathFor(url, prefixes) : url;
    return asset != null
        ? (cacheWidth == null
              ? AssetImage(asset)
              : ResizeImage(AssetImage(asset), width: cacheWidth))
        : NetworkImage(url);
  }

  Widget _fail(BuildContext context, Object? cause) {
    if (errorWidget != null) return errorWidget!(context, imageUrl, cause);
    return fallback ??
        Icon(
          Icons.image_not_supported,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        );
  }

  Widget _network(BuildContext context, int? cW, int? cH) {
    return Image.network(
      imageUrl,
      fit: fit,
      width: width,
      height: height,
      cacheWidth: cW,
      cacheHeight: cH,
      loadingBuilder: placeholder == null
          ? null
          : (ctx, child, progress) =>
                progress == null ? child : placeholder!(ctx, imageUrl),
      errorBuilder: (ctx, err, _) => _fail(ctx, err),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) return _fail(context, 'empty imageUrl');
    int? dims(double? logical, int? explicit) {
      if (explicit != null) return explicit;
      if (logical == null) return null;
      return (logical * MediaQuery.devicePixelRatioOf(context)).toInt();
    }

    final cW = dims(width, cacheWidth);
    final cH = dims(height, cacheHeight);
    final asset = imageUrl.startsWith('http')
        ? assetPathFor(imageUrl, assetPrefixes)
        : imageUrl;
    if (asset == null) return _network(context, cW, cH);
    return Image.asset(
      asset,
      fit: fit,
      width: width,
      height: height,
      cacheWidth: cW,
      cacheHeight: cH,
      errorBuilder: (ctx, _, _) => _network(context, cW, cH),
    );
  }
}
