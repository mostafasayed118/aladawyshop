import 'dart:developer' as dev;

/// User-facing text for caught exceptions — ONE place only (CQ-07).
///
/// Returns a generic bilingual message (repo convention: single string, AR +
/// EN). The original error is logged for support/diagnostics and NEVER
/// reaches the UI — no `$e`, no `toString()` leaks, no backend internals.
String appErrorMessage(Object error) {
  dev.log('app error', error: error);
  return 'تعذرت العملية / Operation failed';
}
