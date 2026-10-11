import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/features/catalog/services/voice_search_recognizer.dart';

import 'voice_search_state.dart';

export 'voice_search_state.dart';

/// Voice entry for the catalog search (TASK T3): mic tap → recognize
/// (AR preferred, EN fallback, else device default) → the recognized words
/// ride the page's EXISTING typed-search path (same field, same debounce,
/// same cubit.search)  no search logic lives here.
class VoiceSearchCubit extends Cubit<VoiceSearchState> {
  final VoiceSearchRecognizer Function() _recognizerBuilder;
  VoiceSearchRecognizer? _recognizer;

  /// FIX-WAVE E-3: initialize is async — until it lands, the status is
  /// still idle, so a rapid second mic tap re-entered start and double-
  /// listened (the platform answers with a false error). The in-flight
  /// guard swallows the second tap.
  bool _starting = false;

  VoiceSearchCubit({required VoiceSearchRecognizer Function() recognizer})
    : _recognizerBuilder = recognizer,
      super(const VoiceSearchState());

  /// Mic tap: start a session  or end the live one (stop() makes the
  /// platform deliver the final result; the status callback returns us
  /// to idle).
  Future<void> toggle() async {
    if (state.status == VoiceSearchStatus.listening) {
      await _recognizer?.stop();
      return;
    }
    if (_starting) return;
    _starting = true;
    try {
      final r = _recognizer ??= _recognizerBuilder();
      bool ok = false;
      try {
        ok = await r.initialize(
          onError: _onRecognizerError,
          onStatus: _onRecognizerStatus,
        );
      } catch (_) {
        ok = false; // platform channel failure  graceful fallback below
      }
      if (isClosed) return;
      if (!ok) {
        // Unavailable or not permitted  the page shows the rationale +
        // open-settings affordance.
        emit(const VoiceSearchState(status: VoiceSearchStatus.denied));
        return;
      }
      emit(const VoiceSearchState(status: VoiceSearchStatus.listening));
      try {
        final localeId = await _pickLocale(r);
        await r.listen(localeId: localeId, onResult: _onUtterance);
      } catch (_) {
        if (!isClosed) {
          emit(const VoiceSearchState(status: VoiceSearchStatus.error));
        }
      }
    } finally {
      _starting = false;
    }
  }

  /// AR+EN locale attempt with EN fallback (TASK T3): first `ar*` platform
  /// locale, else first `en*`, else null (device default). Empty/throwing
  /// `locales()` never blocks the session.
  Future<String?> _pickLocale(VoiceSearchRecognizer r) async {
    try {
      final locales = await r.locales();
      String? pick(bool Function(String) test) {
        for (final l in locales) {
          if (test(l)) return l;
        }
        return null;
      }

      return pick((l) => l.startsWith('ar')) ?? pick((l) => l.startsWith('en'));
    } catch (_) {
      return null;
    }
  }

  void _onUtterance(VoiceUtterance u) {
    if (isClosed) return;
    emit(
      VoiceSearchState(
        status: VoiceSearchStatus.listening,
        words: u.words,
        isFinal: u.isFinal,
      ),
    );
  }

  void _onRecognizerError(VoiceRecognitionError e) {
    if (isClosed) return;
    // Permission-shaped failures → the open-settings state; anything else
    // falls back gracefully to typed search. The field is never touched
    // here, so an error mid-dictation keeps whatever the user typed.
    emit(
      VoiceSearchState(
        status: e.permissionLike
            ? VoiceSearchStatus.denied
            : VoiceSearchStatus.error,
        words: state.words,
      ),
    );
  }

  void _onRecognizerStatus(String status) {
    if (isClosed) return;
    if (status == 'done' || status == 'notListening') {
      emit(
        VoiceSearchState(status: VoiceSearchStatus.idle, words: state.words),
      );
    }
  }

  @override
  Future<void> close() {
    _recognizer?.stop();
    return super.close();
  }
}
