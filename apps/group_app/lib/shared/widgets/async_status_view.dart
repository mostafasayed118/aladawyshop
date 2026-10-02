import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// The group app's one async-state convention for cubit-driven screens.
/// Exactly one branch builds, selected as [ready] -> [loading] -> failure:
///
/// - [ready] non-null  -> the content, verbatim.
/// - [loading] non-null -> conventionally `Center(CircularProgressIndicator)`.
/// - otherwise         -> centered [failureText] ([failureStyle] optional);
///                        with [onRetry] a `str.retry` FilledButton joins it.
///
/// Statuses are mutually exclusive, so call sites hand each slot a ternary
/// and only the live branch is ever built.
class AsyncStatusView extends StatelessWidget {
  final Widget? loading;
  final String failureText;
  final TextStyle? failureStyle;
  final VoidCallback? onRetry;
  final Widget? ready;

  const AsyncStatusView({
    super.key,
    this.loading,
    required this.failureText,
    this.failureStyle,
    this.onRetry,
    this.ready,
  });

  @override
  Widget build(BuildContext context) {
    final ready = this.ready;
    if (ready != null) return ready;
    final loading = this.loading;
    if (loading != null) return loading;
    Widget failure = Text(failureText, style: failureStyle);
    final retry = onRetry;
    if (retry != null) {
      failure = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          failure,
          const SizedBox(height: 12),
          FilledButton(onPressed: retry, child: Text(context.str.retry)),
        ],
      );
    }
    return Center(child: failure);
  }
}
