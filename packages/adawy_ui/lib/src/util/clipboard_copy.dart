import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../feedback/app_toast.dart';

/// Shared fire-and-forget clipboard copy (REUSE-W1 A3, CATALOG-UX round-9
/// pattern): the write is NOT awaited  in a testWidgets FakeAsync the
/// channel reply never arrives, so awaiting it before the follow-up UI
/// stalls the test silently. The confirmation [message] toast lands NOW
/// (house toast, 2026-11-08); [hideFirst] replaces any currently-shown toast
/// first (admin consoles' copy actions).
void copyToClipboard(
  BuildContext context,
  String value, {
  required String message,
  bool hideFirst = false,
}) {
  unawaited(Clipboard.setData(ClipboardData(text: value)));
  showAppToast(
    context,
    message,
    tone: AppToastTone.success,
    hideCurrent: hideFirst,
  );
}
