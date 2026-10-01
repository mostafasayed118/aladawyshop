import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../shared/domain/contact_models.dart';
import '../../data/contact_repository.dart';
import '../../data/remote_contact_repository.dart';

/// One contact-form state: the message being typed and the submit outcome.
/// Validation gates mirror the quote flow's client rules (name present,
/// email contains '@', phone at least 6 chars).
class ContactState extends Equatable {
  final ContactMessage message;
  final bool isSubmitting;
  final String? submittedRef;
  final bool submitFailed;

  const ContactState({
    this.message = const ContactMessage(),
    this.isSubmitting = false,
    this.submittedRef,
    this.submitFailed = false,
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
    bool? submitFailed,
  }) {
    return ContactState(
      message: message ?? this.message,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submittedRef: submittedRef ?? this.submittedRef,
      submitFailed: submitFailed ?? this.submitFailed,
    );
  }

  @override
  List<Object?> get props =>
      [message, isSubmitting, submittedRef, submitFailed];
}

class ContactCubit extends Cubit<ContactState> {
  /// Live-first default: the deployed `pack-contact` backend. Tests/demo
  /// inject [MockContactRepository] explicitly (or via the router's DI
  /// fallback when GetIt is seeded). Exposed read-only so the default wiring
  /// is assertable without submitting (a submit would be a real call).
  final ContactRepository repo;

  ContactCubit({ContactRepository? repo})
      : repo = repo ?? RemoteContactRepository(PackContactApiClient()),
        super(const ContactState());

  void updateName(String value) =>
      emit(state.copyWith(message: state.message.copyWith(name: value)));

  void updateEmail(String value) =>
      emit(state.copyWith(message: state.message.copyWith(email: value)));

  void updatePhone(String value) =>
      emit(state.copyWith(message: state.message.copyWith(phone: value)));

  void updateMessageText(String value) =>
      emit(state.copyWith(message: state.message.copyWith(message: value)));

  Future<void> submit() async {
    if (!state.canSubmit || state.isSubmitting) return;
    emit(state.copyWith(isSubmitting: true, submitFailed: false));
    final result = await repo.submitContact(state.message);
    switch (result) {
      case ContactSuccess(:final reference):
        emit(state.copyWith(isSubmitting: false, submittedRef: reference));
      case ContactFailure():
        emit(state.copyWith(isSubmitting: false, submitFailed: true));
    }
  }

  void startNewMessage() => emit(const ContactState());
}
