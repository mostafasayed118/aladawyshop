import 'package:equatable/equatable.dart';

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
