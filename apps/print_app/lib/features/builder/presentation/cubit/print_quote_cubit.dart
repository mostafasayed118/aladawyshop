import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/domain/print_models.dart';
import '../../data/print_quote_repository.dart';

import 'print_quote_state.dart';

export 'print_quote_state.dart';

class PrintQuoteCubit extends Cubit<PrintQuoteState> {
  final PrintQuoteRepository _repo;

  PrintQuoteCubit({PrintQuoteRepository? repo})
    : _repo = repo ?? MockPrintQuoteRepository(),
      super(const PrintQuoteState());

  /// Selects the single option of the current option-group step.
  void select(String optionId) {
    final spec = switch (PrintQuoteState.stepIdAt(state.step)) {
      'paper' => state.spec.copyWith(paper: optionId),
      'size' => state.spec.copyWith(size: optionId),
      'finish' => state.spec.copyWith(finish: optionId),
      'quantity' => state.spec.copyWith(quantity: optionId),
      _ => state.spec,
    };
    emit(state.copyWith(spec: spec));
  }

  /// Size step  the free-text follow-up for the 'custom' option.
  void setCustomSizeText(String text) =>
      emit(state.copyWith(spec: state.spec.copyWith(customSizeText: text)));

  /// Contact step  free text fields.
  void updateSpec(PrintQuoteSpec spec) => emit(state.copyWith(spec: spec));

  /// Coming from a product detail page ("Get a quote like this").
  void setProduct(String slug) =>
      emit(state.copyWith(spec: state.spec.copyWith(fromProduct: slug)));

  /// Route hand-off: `?from=<slug>` on /builder.
  void applyProduct(String? slug) {
    if (slug != null && slug.isNotEmpty) setProduct(slug);
  }

  void next() {
    if (!state.canProceed) return;
    emit(
      state.copyWith(
        step: (state.step + 1).clamp(0, PrintQuoteState.stepCount - 1),
        clearFailure: true,
      ),
    );
  }

  void back() => emit(
    state.copyWith(
      step: (state.step - 1).clamp(0, PrintQuoteState.stepCount - 1),
    ),
  );

  /// Jumps without validation (progress dots / summary edit).
  void goTo(int step) =>
      emit(state.copyWith(step: step.clamp(0, PrintQuoteState.stepCount - 1)));

  Future<void> submit() async {
    if (!state.canProceed || state.isSubmitting) return;
    emit(state.copyWith(isSubmitting: true, clearFailure: true));
    final result = await _repo.submitQuote(state.spec);
    if (isClosed) return;
    switch (result) {
      case PrintQuoteSuccess(:final reference):
        emit(
          state.copyWith(
            isSubmitting: false,
            submittedRef: reference,
            clearFailure: true,
          ),
        );
      case final PrintQuoteFailure f:
        emit(state.copyWith(isSubmitting: false, failure: f));
    }
  }

  void startNewQuote() => emit(const PrintQuoteState());
}
