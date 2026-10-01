import 'package:url_launcher/url_launcher.dart';

/// Opens an external link (tel / mailto / wa.me / maps). Demo-silent: a
/// launch failure on a device without the target app just does nothing —
/// never crash the portfolio demo over a launcher.
Future<void> launchExternal(String url) async {
  final uri = Uri.parse(url);
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Exception {
    // no-op (see doc)
  }
}
