import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/features/catalog/presentation/cubit/voice_search_cubit.dart';
import 'package:shop_app/features/catalog/services/voice_search_recognizer.dart';

/// FIX-WAVE E-3: initialize is async — during it the status stays idle, so
/// a rapid second mic tap re-entered start, listened TWICE, and the platform
/// answered with a false error state. The in-flight guard swallows the
/// second tap: listening is entered once, no error state ever emits.
void main() {
  test('rapid double start listens once and never emits an error', () async {
    final mic = _OnceRecognizer();
    final c = VoiceSearchCubit(recognizer: () => mic);

    // Two taps in quick succession — the second lands while the first is
    // still inside initialize().
    final first = c.toggle();
    final second = c.toggle();
    await first;
    await second;

    expect(mic.listenCount, 1);
    expect(c.state.status, VoiceSearchStatus.listening);

    await c.close();
  });
}

/// Recognizer fake that mimics the real platform's contract: a listen while
/// an already-listening session is live THROWS (that throw is what turned
/// the double start into a false error state before the guard).
class _OnceRecognizer implements VoiceSearchRecognizer {
  int listenCount = 0;

  @override
  Future<bool> initialize({
    required void Function(VoiceRecognitionError error) onError,
    required void Function(String status) onStatus,
  }) async => true;

  @override
  Future<List<String>> locales() async => const ['ar_EG', 'en_US'];

  @override
  Future<void> listen({
    required void Function(VoiceUtterance utterance) onResult,
    String? localeId,
  }) async {
    listenCount += 1;
    if (listenCount > 1) {
      throw StateError('already listening');
    }
  }

  @override
  Future<void> stop() async {}

  @override
  bool get isListening => listenCount > 0;
}
