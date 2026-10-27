import 'package:url_launcher/url_launcher.dart';

/// Opens an external link (tel / mailto / https). Scheme allow-list:
/// tel, mailto, https ONLY  any other scheme (custom app schemes,
/// javascript:, intent:, PLAIN http:) is dropped before it can reach
/// the platform launcher. Demo-silent: a launch failure on a device
/// without the target app just does nothing, never crash the demo
/// over a launcher.
const _allowedSchemes = {'tel', 'mailto', 'https'};

Future<bool> _platformLaunch(Uri uri, LaunchMode mode) =>
    launchUrl(uri, mode: mode);

Future<void> launchExternal(
  String url, {
  Future<bool> Function(Uri uri, LaunchMode mode) launcher = _platformLaunch,
}) async {
  final uri = Uri.parse(url);
  if (!_allowedSchemes.contains(uri.scheme.toLowerCase())) {
    return; // not on the allow-list  no-op (see doc)
  }
  try {
    await launcher(uri, LaunchMode.externalApplication);
  } on Exception {
    // no-op (see doc)
  }
}
