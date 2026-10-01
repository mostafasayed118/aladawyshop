/// Maps an incoming deep-link URI to an in-app GoRouter path, or null when
/// the URI isn't ours (caller falls back to '/').
///
/// Custom scheme form: `adawy://app/<route>` — the host MUST be the
/// constant 'app', because Dart's Uri parsing puts the first segment of a
/// `scheme://host/path` URL into the HOST (adawy://product/pack/x →
/// host 'product', path '/pack/x'), so route segments can never live
/// there. With host 'app', adawy://app/product/pack/x → '/product/pack/x'
/// which matches the GoRouter routes 1:1 (and https links later match the
/// same paths).
String? deepLinkPath(Uri uri) {
  if (uri.scheme != 'adawy') return null;
  if (uri.host != 'app') return null;
  return uri.path.isEmpty ? '/' : uri.path;
}
