import 'package:speech_to_text/speech_to_text.dart' as stt;

/// One recognized utterance — partial while speaking, terminal when [isFinal].
class VoiceUtterance {
  final String words;
  final bool isFinal;
  const VoiceUtterance(this.words, this.isFinal);
}

/// A recognition failure. [code] is the raw platform error marker — never
/// displayed; the cubit routes permission-shaped codes to the no-permission
/// state and everything else to the generic voice-error state.
class VoiceRecognitionError {
  final String code;
  final bool permanent;
  const VoiceRecognitionError(this.code, {this.permanent = false});

  /// Android 'error_no_permission' style + iOS 'not_authorized' style.
  bool get permissionLike =>
      code.contains('permission') || code.contains('authorized');
}

/// TASK T3 seam — the ONLY surface a test fakes. Mirrors the speech_to_text
/// calls voice search needs; plugin types never cross this file, so a fake
/// recognizer needs no platform channels.
abstract class VoiceSearchRecognizer {
  /// Requests mic + speech permissions and warms the platform recognizer.
  /// [onError]/[onStatus] receive events for the whole session — the plugin
  /// delivers listen-time errors through the initialize-time handler.
  Future<bool> initialize({
    required void Function(VoiceRecognitionError error) onError,
    required void Function(String status) onStatus,
  });

  /// Platform locale ids available for recognition (e.g. `ar_EG`, `en_US`).
  Future<List<String>> locales();

  /// Starts a listening session in [localeId] (null = device default),
  /// streaming partial + final results into [onResult].
  Future<void> listen({
    required void Function(VoiceUtterance utterance) onResult,
    String? localeId,
  });

  /// Ends the session — the platform then delivers the terminal result.
  Future<void> stop();

  bool get isListening;
}

class SpeechToTextRecognizer implements VoiceSearchRecognizer {
  final stt.SpeechToText _stt = stt.SpeechToText();

  @override
  Future<bool> initialize({
    required void Function(VoiceRecognitionError) onError,
    required void Function(String) onStatus,
  }) => _stt.initialize(
    onError: (e) =>
        onError(VoiceRecognitionError(e.errorMsg, permanent: e.permanent)),
    onStatus: onStatus,
  );

  @override
  Future<List<String>> locales() async => [
    for (final l in await _stt.locales()) l.localeId,
  ];

  @override
  Future<void> listen({
    required void Function(VoiceUtterance) onResult,
    String? localeId,
  }) => _stt.listen(
    onResult: (r) => onResult(VoiceUtterance(r.recognizedWords, r.finalResult)),
    listenOptions: stt.SpeechListenOptions(
      partialResults: true,
      cancelOnError: false,
      // Short search phrases, not dictation paragraphs.
      listenMode: stt.ListenMode.search,
      localeId: localeId,
    ),
  );

  @override
  Future<void> stop() => _stt.stop();

  @override
  bool get isListening => _stt.isListening;
}
