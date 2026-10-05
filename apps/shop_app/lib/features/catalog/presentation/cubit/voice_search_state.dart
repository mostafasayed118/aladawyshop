import 'package:equatable/equatable.dart';

enum VoiceSearchStatus { idle, listening, denied, error }

class VoiceSearchState extends Equatable {
  final VoiceSearchStatus status;

  /// Live recognized words (partials included) — the page fills the search
  /// field from this; empty = nothing recognized (silent no-op on the UI).
  final String words;

  /// True on the terminal result of the session.
  final bool isFinal;

  const VoiceSearchState({
    this.status = VoiceSearchStatus.idle,
    this.words = '',
    this.isFinal = false,
  });

  @override
  List<Object?> get props => [status, words, isFinal];
}
