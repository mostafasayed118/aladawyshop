import 'dart:developer' as developer;

/// Severity of an [AdawyLogEntry].
enum AdawyLogLevel { debug, info, warning, error }

/// One diagnostic record. [message] carries CODES/IDS/COUNTS only —
/// NEVER emails, phones, tokens, names or payload fragments (the D2
/// discipline generalized: raw exceptions from decoders may quote the
/// decoded source, so interpolate an error object only when its text is
/// known PII-free — a status code, an enum name, a count).
class AdawyLogEntry {
  final AdawyLogLevel level;

  /// PII-safe message: stable codes/ids/counts, never user data.
  final String message;

  /// Routing tag, e.g. 'sync.transport', 'shop.shop_auth_uid' — the
  /// emitting site, so a sink can filter or attribute.
  final String? context;

  const AdawyLogEntry({
    required this.level,
    required this.message,
    this.context,
  });

  @override
  String toString() =>
      context == null ? '[${level.name}] $message' : '[$context] $message';
}

/// A log destination. The default is [DeveloperLogSink] (dart:developer —
/// visible in `flutter run` consoles and DevTools). Registering a different
/// sink (Sentry, crashlytics, file) is ONE assignment — zero call-site
/// changes.
abstract class AdawyLogSink {
  void emit(AdawyLogEntry entry);
}

/// Default sink: dart:developer `log` with the package:logging severity
/// convention (debug=500, info=800, warning=900, error=1000) so DevTools
/// level filters work unchanged. No new packages — dart:developer only.
class DeveloperLogSink implements AdawyLogSink {
  const DeveloperLogSink();

  static int _severity(AdawyLogLevel level) => switch (level) {
    AdawyLogLevel.debug => 500,
    AdawyLogLevel.info => 800,
    AdawyLogLevel.warning => 900,
    AdawyLogLevel.error => 1000,
  };

  @override
  void emit(AdawyLogEntry entry) => developer.log(
    entry.context == null
        ? entry.message
        : '[${entry.context}] ${entry.message}',
    name: 'adawy',
    level: _severity(entry.level),
  );
}

/// The ONE diagnostic channel for Adawy apps.
///
/// Rules (binding):
/// - NO PII, ever — codes/ids/counts only (see [AdawyLogEntry.message]).
/// - Logging is ADDITIVE: a log call must never change user-facing failure
///   mapping, Either/failure states, or control flow.
/// - Catch sites are instrumented OPPORTUNISTICALLY: the sites named in
///   audit 2026-10-04b #3 + the gateway half get explicit calls now; the
///   remaining bare `catch (_)` sites gain logging only in future
///   tasks that already touch their files — no sweep commits.
final class AdawyLog {
  /// The active destination. Assign to re-route every call site at once
  /// (tests assign a capturing sink; production may register Sentry later).
  static AdawyLogSink sink = const DeveloperLogSink();

  const AdawyLog._();

  static void debug(String message, {String? context}) =>
      _emit(AdawyLogLevel.debug, message, context);
  static void info(String message, {String? context}) =>
      _emit(AdawyLogLevel.info, message, context);
  static void warning(String message, {String? context}) =>
      _emit(AdawyLogLevel.warning, message, context);
  static void error(String message, {String? context}) =>
      _emit(AdawyLogLevel.error, message, context);

  static void _emit(AdawyLogLevel level, String message, String? context) =>
      sink.emit(
        AdawyLogEntry(level: level, message: message, context: context),
      );
}
