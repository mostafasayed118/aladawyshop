import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/data/mock_options.dart';
import '../../../../shared/domain/print_models.dart';
import '../../data/print_quote_repository.dart';

/// One wizard state: current step (0..4), the spec being built and the
/// submit outcome. The step machine is ID-KEYED over [printOptionGroups]
/// (paper → size → finish → quantity → merged contact) — behavior keys on
/// the group id, never on a raw index, so reordering or inserting groups
/// (the future extraction seed) touches data, not logic.
class PrintQuoteState extends Equatable {
  final int step;
  final PrintQuoteSpec spec;
  final bool isSubmitting;
  final String? submittedRef;

  /// Set when [PrintQuoteRepository.submitQuote] returned
  /// [PrintQuoteFailure]; the UI renders the localized error,
  /// [PrintQuoteFailure.detail] stays diagnostic (log only).
  final PrintQuoteFailure? failure;

  const PrintQuoteState({
    this.step = 0,
    this.spec = const PrintQuoteSpec(),
    this.isSubmitting = false,
    this.submittedRef,
    this.failure,
  });

  bool get isDone => submittedRef != null;

  /// Total wizard steps: the option groups + the merged contact step.
  static int get stepCount => printOptionGroups.length + 1;

  /// Id of the step at [step] — the contact step trails the data-driven
  /// groups.
  static String stepIdAt(int step) => step < printOptionGroups.length
      ? printOptionGroups[step].id
      : 'contact';

  String get _stepId => stepIdAt(step);

  /// Per-contact-field validity — the SAME rules [canProceed] gates on,
  /// exposed so the UI can flag a field the user just left (validate on
  /// leave, PRINT-R1). Unknown/optional fields are trivially valid.
  bool contactFieldValid(String field) => switch (field) {
    'firstName' => spec.firstName.trim().isNotEmpty,
    'lastName' => spec.lastName.trim().isNotEmpty,
    'email' => spec.email.contains('@'),
    'phone' => spec.phone.trim().length >= 6,
    _ => true,
  };

  /// Size step's text follow-up: required only when the custom option is
  /// the selected size.
  bool get customSizeTextValid =>
      spec.size != 'custom' ||
      (spec.customSizeText?.trim().isNotEmpty ?? false);

  /// Gate for the Next button — every step states its own requirement,
  /// composed from the per-field rules above.
  bool get canProceed => switch (_stepId) {
    'paper' => spec.paper != null,
    'size' => spec.size != null && customSizeTextValid,
    'finish' => spec.finish != null,
    'quantity' => spec.quantity != null,
    _ => contactFieldValid('firstName') &&
        contactFieldValid('lastName') &&
        contactFieldValid('email') &&
        contactFieldValid('phone'),
  };

  PrintQuoteState copyWith({
    int? step,
    PrintQuoteSpec? spec,
    bool? isSubmitting,
    String? submittedRef,
    PrintQuoteFailure? failure,
    bool clearFailure = false,
  }) {
    return PrintQuoteState(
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

  /// Size step — the free-text follow-up for the 'custom' option.
  void setCustomSizeText(String text) =>
      emit(state.copyWith(spec: state.spec.copyWith(customSizeText: text)));

  /// Contact step — free text fields.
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
    state.copyWith(step: (state.step - 1).clamp(0, PrintQuoteState.stepCount - 1)),
  );

  /// Jumps without validation (progress dots / summary edit).
  void goTo(int step) =>
      emit(state.copyWith(step: step.clamp(0, PrintQuoteState.stepCount - 1)));

  Future<void> submit() async {
    if (!state.canProceed || state.isSubmitting) return;
    emit(state.copyWith(isSubmitting: true, clearFailure: true));
    final result = await _repo.submitQuote(state.spec);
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
