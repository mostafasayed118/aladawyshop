import 'package:adawy_auth/adawy_auth.dart' show AuthFailure;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/chat_auth_boundary.dart';
import '../../data/chat_auth_gateway.dart';

enum ChatAuthStatus { unknown, signedOut, busy, verifyEmail, signedIn, failure }

class ChatAuthState extends Equatable {
  final ChatAuthStatus status;
  final ChatIdentity? identity;

  /// The email a verification link was sent to (verifyEmail state).
  final String? pendingEmail;

  /// Bilingual error text (error state) — never carries tokens.
  final String? message;

  const ChatAuthState({
    this.status = ChatAuthStatus.unknown,
    this.identity,
    this.pendingEmail,
    this.message,
  });

  ChatAuthState copyWith({
    ChatAuthStatus? status,
    ChatIdentity? identity,
    String? pendingEmail,
    String? message,
  }) => ChatAuthState(
    status: status ?? this.status,
    identity: identity ?? this.identity,
    pendingEmail: pendingEmail ?? this.pendingEmail,
    message: message,
  );

  @override
  List<Object?> get props => [status, identity, pendingEmail, message];
}

/// Customer chat session (G4a): signup (email + password + display name),
/// login, restore via the refresh grant, sign-out, and the verify-email
/// state. Customers do NOT pass the 4-layer gate — that becomes an optional
/// app-lock in G5.
class ChatAuthCubit extends Cubit<ChatAuthState> {
  final ChatAuthGateway gateway;

  ChatAuthCubit(this.gateway) : super(const ChatAuthState());

  /// Runs once from the chat tab's first build: re-mint the stored session
  /// (refresh grant) or land on the signed-out sheet.
  Future<void> bootstrap() async {
    if (state.status != ChatAuthStatus.unknown) return;
    final identity = await gateway.restore();
    if (isClosed) return;
    if (identity == null) {
      emit(const ChatAuthState(status: ChatAuthStatus.signedOut));
    } else {
      emit(ChatAuthState(status: ChatAuthStatus.signedIn, identity: identity));
    }
  }

  Future<void> signIn(String email, String password) async {
    emit(state.copyWith(status: ChatAuthStatus.busy, message: null));
    final r = await gateway.login(email: email, password: password);
    if (isClosed) return;
    r.fold(
      (f) => emit(
        ChatAuthState(
          status: ChatAuthStatus.failure,
          message: f.message,
          identity: null,
        ),
      ),
      (identity) {
        if (identity == null) {
          emit(
            const ChatAuthState(
              status: ChatAuthStatus.failure,
              message:
                  'تعذّر الاتصال بالسيرفر — جرب تاني / Network unreachable — try again',
            ),
          );
          return;
        }
        emit(
          ChatAuthState(status: ChatAuthStatus.signedIn, identity: identity),
        );
      },
    );
  }

  Future<void> createAccount(
    String email,
    String password,
    String displayName,
  ) async {
    emit(state.copyWith(status: ChatAuthStatus.busy, message: null));
    final r = await gateway.signUp(
      email: email,
      password: password,
      displayName: displayName,
    );
    if (isClosed) return;
    final failure = r.fold<AuthFailure?>((f) => f, (_) => null);
    if (failure != null) {
      emit(
        ChatAuthState(
          status: ChatAuthStatus.failure,
          message: failure.message,
          identity: null,
        ),
      );
      return;
    }
    final outcome = r.getOrElse(
      () => throw StateError('Either has no right value'),
    );
    if (outcome.needsEmailConfirmation) {
      emit(
        ChatAuthState(
          status: ChatAuthStatus.verifyEmail,
          pendingEmail: email.trim(),
        ),
      );
      return;
    }
    // Auto-confirm project: a real session is already in storage.
    final identity = await gateway.restore();
    if (isClosed) return;
    if (identity == null) {
      emit(
        const ChatAuthState(
          status: ChatAuthStatus.failure,
          message: 'حصل خطأ — جرب تاني / Something went wrong — try again',
        ),
      );
    } else {
      emit(ChatAuthState(status: ChatAuthStatus.signedIn, identity: identity));
    }
  }

  Future<void> signOut() async {
    emit(state.copyWith(status: ChatAuthStatus.busy, message: null));
    await gateway.signOut();
    if (isClosed) return;
    emit(const ChatAuthState(status: ChatAuthStatus.signedOut));
  }
}
