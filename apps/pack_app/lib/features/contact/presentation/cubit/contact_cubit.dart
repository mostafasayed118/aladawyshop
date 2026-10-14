import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/contact_repository.dart';
import '../../data/remote_contact_repository.dart';

import 'contact_state.dart';

export 'contact_state.dart';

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
    emit(state.copyWith(isSubmitting: true, clearFailure: true));
    final result = await repo.submitContact(state.message);
    if (isClosed) return;
    switch (result) {
      case ContactSuccess(:final reference):
        emit(
          state.copyWith(
            isSubmitting: false,
            submittedRef: reference,
            clearFailure: true,
          ),
        );
      case final ContactFailure f:
        emit(state.copyWith(isSubmitting: false, failure: f));
    }
  }

  void startNewMessage() => emit(const ContactState());
}
