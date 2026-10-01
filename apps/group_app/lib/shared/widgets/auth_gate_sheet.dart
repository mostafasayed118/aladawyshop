import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The signed-out greeting sheet (G4a scope 3) — ONE shared implementation
/// for both trigger moments: the shell's chat-tab tap (build_group_router)
/// and a sign-out performed on the chat page. The CTAs push the G4a auth
/// routes (context.push — HARD RULE 3).
Future<void> showGroupAuthSheet(BuildContext context) {
  final str = context.str;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              str.groupAuthSignedOutTitle,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              str.groupAuthSignedOutBody,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                context.push('/auth/login');
              },
              child: Text(str.groupAuthLoginCta),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                context.push('/auth/signup');
              },
              child: Text(str.groupAuthCreateAccountCta),
            ),
          ],
        ),
      ),
    ),
  );
}
