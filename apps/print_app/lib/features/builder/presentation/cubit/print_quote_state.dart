import 'package:adawy_core/adawy_core.dart';
import 'package:equatable/equatable.dart';

import '../../../../shared/data/mock_options.dart';
import '../../../../shared/domain/print_models.dart';
import '../../data/print_quote_repository.dart';

/// One wizard state: current step (0..4), the spec being built and the
/// submit outcome. The step machine is ID-KEYED over [printOptionGroups]
/// (paper → size → finish → quantity → merged contact)  behavior keys on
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

  /// Id of the step at [step]  the contact step trails the data-driven
  /// groups.
  static String stepIdAt(int step) =>
      step < printOptionGroups.length ? printOptionGroups[step].id : 'contact';

  String get _stepId => stepIdAt(step);

  /// Per-contact-field validity  the SAME rules [canProceed] gates on,
  /// exposed so the UI can flag a field the user just left (validate on
  /// leave, PRINT-R1). Unknown/optional fields are trivially valid.
  bool contactFieldValid(String field) => switch (field) {
    'firstName' => spec.firstName.trim().isNotEmpty,
    'lastName' => spec.lastName.trim().isNotEmpty,
    'email' => _isValidEmail(spec.email),
    'phone' => isValidEgyptianPhone(spec.phone),
    _ => true,
  };

  /// Size step's text follow-up: required only when the custom option is
  /// the selected size.
  bool get customSizeTextValid =>
      spec.size != 'custom' ||
      (spec.customSizeText?.trim().isNotEmpty ?? false);

  /// Gate for the Next button  every step states its own requirement,
  /// composed from the per-field rules above.
  bool get canProceed => switch (_stepId) {
    'paper' => spec.paper != null,
    'size' => spec.size != null && customSizeTextValid,
    'finish' => spec.finish != null,
    'quantity' => spec.quantity != null,
    _ =>
      contactFieldValid('firstName') &&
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

final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Mirrors the server email gate: supabase/functions/_shared/validate.ts:6-9
/// (isValidEmail) on the RAW string, exactly as the server measures it.
/// No trim, same 3..254 length window, same ^[^@\s]+@[^@\s]+\.[^@\s]+$
/// shape (dot-required TLD, no whitespace). Server stays the strict
/// floor; this is the client-side catch-up.
bool _isValidEmail(String email) =>
    email.length >= 3 &&
    email.length <= 254 &&
    _emailShape.hasMatch(email);
