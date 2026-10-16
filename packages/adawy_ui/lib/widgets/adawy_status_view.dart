import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// One async-state convention for cubit-driven screens (kit member W4:
/// promoted verbatim from group_app's `AsyncStatusView`  the composite IS
/// the third kit member: loading stays a caller slot and the failure branch
/// keeps the centered Text + optional `str.retry` FilledButton shape).
/// Exactly one branch builds, selected as [ready] -> [loading] -> failure:
///
/// - [ready] non-null  -> the content, verbatim.
/// - [loading] non-null -> conventionally `Center(CircularProgressIndicator)`.
/// - otherwise         -> centered [failureText] ([failureStyle] optional);
///                        with [onRetry] a `str.retry` FilledButton joins it.
///
/// Statuses are mutually exclusive, so call sites hand each slot a ternary
/// and only the live branch is ever built.
class AdawyStatusView extends StatelessWidget {
  final Widget? ready;
  final Widget? loading;
  final String failureText;
  final TextStyle? failureStyle;
  final VoidCallback? onRetry;

  const AdawyStatusView({
    super.key,
    this.ready,
    this.loading,
    required this.failureText,
    this.failureStyle,
    this.onRetry,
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
