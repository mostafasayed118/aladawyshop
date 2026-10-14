import 'package:url_launcher/url_launcher.dart';

/// Opens an external link (tel / mailto / https). Scheme allow-list:
/// tel, mailto, https, http ONLY  any other scheme (custom app
/// schemes, javascript:, intent:, ...) is dropped before it can reach
/// the platform launcher. Demo-silent: a launch failure on a device
/// without the target app just does nothing, never crash the demo
/// over a launcher.
const _allowedSchemes = {'tel', 'mailto', 'https', 'http'};

Future<void> launchExternal(String url) async {
  final uri = Uri.parse(url);
  if (!_allowedSchemes.contains(uri.scheme.toLowerCase())) {
    return; // not on the allow-list  no-op (see doc)
  }
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    // no-op (see doc)
  }
}
