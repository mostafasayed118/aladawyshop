import 'package:equatable/equatable.dart';

import '../../../../shared/domain/contact_models.dart';
import '../../data/contact_repository.dart';

/// One contact-form state: the message being typed and the submit outcome.
/// Validation gates mirror the quote flow's client rules (name present,
/// email contains '@', phone at least 6 chars).
/// TASK T6: the submit outcome carries the TYPED failure (`failure != null`
/// means failed) instead of a bare bool flag.
class ContactState extends Equatable {
  final ContactMessage message;
  final bool isSubmitting;
  final String? submittedRef;

  /// Set when [ContactRepository.submitContact] returned [ContactFailure];
  /// the UI renders the localized error, [ContactFailure.detail] stays
  /// diagnostic.
  final ContactFailure? failure;

  const ContactState({
    this.message = const ContactMessage(),
    this.isSubmitting = false,
    this.submittedRef,
    this.failure,
  });

  bool get isDone => submittedRef != null;

  /// Gate for the submit button — same reachability bar as the wizard's
  /// contact step (canProceed step 8 in BagBuilderState).
  bool get canSubmit =>
      message.name.trim().isNotEmpty &&
      message.email.contains('@') &&
      message.phone.trim().length >= 6;

  ContactState copyWith({
    ContactMessage? message,
    bool? isSubmitting,
    String? submittedRef,
    ContactFailure? failure,
    bool clearFailure = false,
  }) {
    return ContactState(
      message: message ?? this.message,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submittedRef: submittedRef ?? this.submittedRef,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [message, isSubmitting, submittedRef, failure];
}
