import 'package:adawy_core/adawy_core.dart';
import 'package:equatable/equatable.dart';

import '../../../../shared/domain/contact_models.dart';
import '../../data/contact_repository.dart';

/// One contact-form state: the message being typed and the submit outcome.
/// Validation gates mirror the quote flow's client rules (name present,
/// email passes the server email rule (validate.ts mirror), phone passes
/// the shared Egyptian mobile rule  SW-2, adawy_core
/// isValidEgyptianPhone).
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

  /// Gate for the submit button  same reachability bar as the wizard's
  /// contact step (canProceed step 8 in BagBuilderState).
  bool get canSubmit =>
      message.name.trim().isNotEmpty &&
      _isValidEmail(message.email) &&
      isValidEgyptianPhone(message.phone);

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
