/// URL-prefix → asset-dir table for pack_app's bundled imagery.
///
/// Moved out of the deleted pack image widget verbatim: the bundle in
/// `assets/pack/` mirrors these aladawypack.com files 1:1. Passed to
/// [AdawyProductImage] via `assetPrefixes` — the mapping stays pack-owned,
/// the widget stays generic.
abstract final class PackAssetPrefixes {
  static const table = <String, String>{
    'https://aladawypack.com/wp-content/uploads/2026/09/':
        'assets/pack/products/',
    'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/partners/':
        'assets/pack/partners/',
    'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/leadership/':
        'assets/pack/leadership/',
    'https://aladawypack.com/wp-content/themes/aladawy-pack/assets/factory/':
        'assets/pack/factory/',
  };
}
