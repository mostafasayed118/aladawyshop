import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared fire-and-forget clipboard copy (REUSE-W1 A3, CATALOG-UX round-9
/// pattern): the write is NOT awaited  in a testWidgets FakeAsync the
/// channel reply never arrives, so awaiting it before the follow-up UI
/// stalls the test silently. The confirmation [message] snackbar lands
/// NOW; [hideFirst] replaces any currently-shown snackbar first (admin
/// consoles' copy actions).
void copyToClipboard(
  BuildContext context,
  String value, {
  required String message,
  bool hideFirst = false,
}) {
  unawaited(Clipboard.setData(ClipboardData(text: value)));
  final messenger = ScaffoldMessenger.of(context);
  if (hideFirst) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  } else {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}
