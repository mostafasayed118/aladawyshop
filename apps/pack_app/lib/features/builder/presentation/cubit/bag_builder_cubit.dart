import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/domain/pack_models.dart';
import '../../data/pack_repository.dart';

/// One wizard state: current step (0..8), the spec being built and the
/// submit outcome. Option ids reference [buildOptions] in mock_data.
/// TASK T6: the submit outcome carries the TYPED failure (`failure != null`
/// means failed) instead of a bare bool flag.
class BagBuilderState extends Equatable {
  final int step;
  final BuildSpec spec;
  final bool isSubmitting;
  final String? submittedRef;

  /// Set when [PackRepository.submitQuote] returned [QuoteFailure]; the UI
  /// renders the localized error, [QuoteFailure.detail] stays diagnostic.
  final QuoteFailure? failure;

  const BagBuilderState({
    this.step = 0,
    this.spec = const BuildSpec(),
    this.isSubmitting = false,
    this.submittedRef,
    this.failure,
  });

  bool get isDone => submittedRef != null;

  /// Gate for the Next button — every step states its own requirement
  /// (extras are optional; contact needs a name and a reachable address).
  bool get canProceed => switch (step) {
    0 => spec.layers != null,
    1 => spec.shape != null,
    2 => spec.size != null,
    3 => spec.materialFamily != null,
    4 => spec.finish != null,
    5 => true,
    6 => spec.quantity != null,
    7 => spec.firstName.trim().isNotEmpty && spec.lastName.trim().isNotEmpty,
    _ => spec.email.contains('@') && spec.phone.trim().length >= 6,
  };

  BagBuilderState copyWith({
    int? step,
    BuildSpec? spec,
    bool? isSubmitting,
    String? submittedRef,
    QuoteFailure? failure,
    bool clearFailure = false,
  }) {
    return BagBuilderState(
      step: step ?? this.step,
      spec: spec ?? this.spec,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submittedRef: submittedRef ?? this.submittedRef,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [step, spec, isSubmitting, submittedRef, failure];
}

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

  /// Step 5 — extras are multi-select.
  void toggleExtra(String optionId) {
    final extras = [...state.spec.extras];
    extras.contains(optionId) ? extras.remove(optionId) : extras.add(optionId);
    emit(state.copyWith(spec: state.spec.copyWith(extras: extras)));
  }

  /// Contact steps (7-8) — free text fields.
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
