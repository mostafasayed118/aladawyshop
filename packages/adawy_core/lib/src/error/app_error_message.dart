import 'dart:developer' as dev;

/// User-facing text for caught exceptions — ONE place only (CQ-07).
///
/// Returns a generic bilingual message (repo convention: single string, AR +
/// EN). The original error is logged for support/diagnostics and NEVER
/// reaches the UI — no `$e`, no `toString()` leaks, no backend internals.
/// Pass the catch's stack (`catch (e, s)` → `stack: s`) so diagnostics keep
/// the trace (audit #3 minor); existing two-arg call sites stay valid.
String appErrorMessage(Object error, {StackTrace? stack}) {
  dev.log('app error', error: error, stackTrace: stack);
  return 'تعذرت العملية / Operation failed';
}
