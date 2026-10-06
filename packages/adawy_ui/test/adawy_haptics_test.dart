import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// R3 test session: the kit's haptics seam is the ONLY door into
/// [HapticFeedback] — this pins the exact platform-channel message each
/// entry point fires (captured via the TestDefaultBinaryMessenger mock on
/// SystemChannels.platform), plus the never-crash guarantee on a channel
/// error (the _guard contract).
void main() {
  group('AdawyHaptics platform-channel contract', () {
    late List<(String, Object?)> calls;

    setUp(() {
      calls = <(String, Object?)>[];
      // Flutter 3.47 SDK: every HapticFeedback method sends the channel
      // method 'HapticFeedback.vibrate' with a 'HapticFeedbackType.*'
      // ARGUMENT — the exact type is the contract under test.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method.startsWith('HapticFeedback')) {
              calls.add((call.method, call.arguments));
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('success fires HapticFeedbackType.mediumImpact', (
      tester,
    ) async {
      AdawyHaptics.success();
      await tester.pump();
      expect(calls, [
        ('HapticFeedback.vibrate', 'HapticFeedbackType.mediumImpact'),
      ]);
    });

    testWidgets('light fires HapticFeedbackType.lightImpact', (tester) async {
      AdawyHaptics.light();
      await tester.pump();
      expect(calls, [
        ('HapticFeedback.vibrate', 'HapticFeedbackType.lightImpact'),
      ]);
    });

    testWidgets('selection fires HapticFeedbackType.selectionClick', (
      tester,
    ) async {
      AdawyHaptics.selection();
      await tester.pump();
      expect(calls, [
        ('HapticFeedback.vibrate', 'HapticFeedbackType.selectionClick'),
      ]);
    });

    testWidgets('a channel error is swallowed (never crashes a UI path)', (
      tester,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            throw PlatformException(code: 'no-haptics');
          });
      AdawyHaptics.success();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
