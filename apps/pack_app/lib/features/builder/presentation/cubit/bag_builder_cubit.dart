import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/domain/pack_models.dart';
import '../../data/pack_repository.dart';

import 'bag_builder_state.dart';

export 'bag_builder_state.dart';

class BagBuilderCubit extends Cubit<BagBuilderState> {
  final PackRepository _repo;

  BagBuilderCubit({PackRepository? repo})
    : _repo = repo ?? MockPackRepository(),
      super(const BagBuilderState());

  /// Selects the single option of the current step (steps 0-4 and 6).
  void select(String optionId) {
    final spec = switch (state.step) {
      0 => state.spec.copyWith(layers: optionId),
      1 => state.spec.copyWith(shape: optionId),
      2 => state.spec.copyWith(size: optionId),
      3 => state.spec.copyWith(materialFamily: optionId),
      4 => state.spec.copyWith(finish: optionId),
      6 => state.spec.copyWith(quantity: optionId),
      _ => state.spec,
    };
    emit(state.copyWith(spec: spec));
  }

  /// Step 5  extras are multi-select.
  void toggleExtra(String optionId) {
    final extras = [...state.spec.extras];
    extras.contains(optionId) ? extras.remove(optionId) : extras.add(optionId);
    emit(state.copyWith(spec: state.spec.copyWith(extras: extras)));
  }

  /// Contact steps (7-8)  free text fields.
  void updateSpec(BuildSpec spec) => emit(state.copyWith(spec: spec));

  /// Coming from a product detail page ("Build yours like this").
  void setProduct(String slug) =>
      emit(state.copyWith(spec: state.spec.copyWith(product: slug)));

  /// Route hand-off: `?from=<slug>` on /builder.
  void applyProduct(String? slug) {
    if (slug != null && slug.isNotEmpty) setProduct(slug);
  }

  void next() {
    if (!state.canProceed) return;
    emit(
      state.copyWith(step: (state.step + 1).clamp(0, 8), clearFailure: true),
    );
  }

  void back() => emit(state.copyWith(step: (state.step - 1).clamp(0, 8)));

  /// Jumps without validation (progress dots / summary edit).
  void goTo(int step) => emit(state.copyWith(step: step.clamp(0, 8)));

  Future<void> submit() async {
    if (!state.canProceed || state.isSubmitting) return;
    emit(state.copyWith(isSubmitting: true, clearFailure: true));
    final result = await _repo.submitQuote(state.spec);
    if (isClosed) return;
    switch (result) {
      case QuoteSuccess(:final reference):
        emit(
          state.copyWith(
            isSubmitting: false,
            submittedRef: reference,
            clearFailure: true,
          ),
        );
      case final QuoteFailure f:
        emit(state.copyWith(isSubmitting: false, failure: f));
    }
  }

  void startNewQuote() => emit(const BagBuilderState());
}
