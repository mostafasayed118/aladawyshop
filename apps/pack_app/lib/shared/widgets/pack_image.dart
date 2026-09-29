import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Offline-first image for pack_app: bundled asset first, then the network
/// (for URLs we don't bundle), then the caller's icon placeholder.
///
/// Mirrors [CachedNetworkImage]'s constructor surface so call sites swap by
/// renaming the class. Asset paths are derived from the known aladawypack.com
/// URL patterns — the bundle in `assets/pack/` mirrors those files 1:1.
class PackImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget Function(BuildContext, String, dynamic)? errorWidget;
  final Widget Function(BuildContext, String)? placeholder;

  const PackImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.errorWidget,
    this.placeholder,
  });

  /// Maps a known aladawypack.com image URL to its bundled asset path, or
  /// null when the URL isn't part of the bundle (network fallback applies).
  static String? assetPathFor(String url) {
    const prefixes = <String, String>{
      'https://aladawypack.com/wp-content/uploads/2026/09/':
          'assets/pack/products/',
      'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/partners/':
          'assets/pack/partners/',
      'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/':
          'assets/pack/leadership/',
    };
    for (final entry in prefixes.entries) {
      if (url.startsWith(entry.key) && url.endsWith('.webp')) {
        return '${entry.value}${url.substring(entry.key.length)}';
      }
    }
    return null;
  }

  /// ImageProvider variant (CircleAvatar backgrounds and friends).
  static ImageProvider providerFor(String url) {
    final asset = assetPathFor(url);
    return asset != null ? AssetImage(asset) : CachedNetworkImageProvider(url);
  }

  Widget _network(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      width: width,
      height: height,
      errorWidget: errorWidget ?? (_, _, _) => const SizedBox.shrink(),
      placeholder: placeholder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final asset = assetPathFor(imageUrl);
    if (asset == null) return _network(context);
    return Image.asset(
      asset,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, _, _) => _network(context),
    );
  }
}
