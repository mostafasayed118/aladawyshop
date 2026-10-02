import 'package:adawy_auth/adawy_auth.dart'
    show AuthErrorL10n, AuthErrorCode, AuthFailure;
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_l10n/l10n_x.dart';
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

  /// Stable failure code (G-4 — parity with adawy_auth's AuthState.code).
  /// Pages render it localized via [chatAuthErrorText]; the raw failure
  /// text never crosses into the UI.
  final AuthErrorCode? code;

  const ChatAuthState({
    this.status = ChatAuthStatus.unknown,
    this.identity,
    this.pendingEmail,
    this.code,
  });

  ChatAuthState copyWith({
    ChatAuthStatus? status,
    ChatIdentity? identity,
    String? pendingEmail,
    AuthErrorCode? code,
  }) => ChatAuthState(
    status: status ?? this.status,
    identity: identity ?? this.identity,
    pendingEmail: pendingEmail ?? this.pendingEmail,
    code: code,
  );

  @override
  List<Object?> get props => [status, identity, pendingEmail, code];
}

/// The ONE chat-auth failure → text mapping (G-4): a known S-7 code renders
/// via the shared authError table, the chat network case keeps the group's
/// own wording, and a codeless failure falls back to the generic line.
/// Pages call this — never AuthFailure.message.
String chatAuthErrorText(AppStrings str, AuthErrorCode? code) => switch (code) {
  AuthErrorCode.networkFallback => str.groupAuthNetworkError,
  null => str.groupAuthGenericError,
  _ => str.authError(code),
};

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
    emit(state.copyWith(status: ChatAuthStatus.busy));
    final r = await gateway.login(email: email, password: password);
    if (isClosed) return;
    r.fold(
      (f) => emit(ChatAuthState(status: ChatAuthStatus.failure, code: f.code)),
      (identity) {
        if (identity == null) {
          // Right(null) = the shared repo fell back to its offline demo gate
          // — customers get the network code, never demo credentials.
          emit(
            const ChatAuthState(
              status: ChatAuthStatus.failure,
              code: AuthErrorCode.networkFallback,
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
    emit(state.copyWith(status: ChatAuthStatus.busy));
    final r = await gateway.signUp(
      email: email,
      password: password,
      displayName: displayName,
    );
    if (isClosed) return;
    final failure = r.fold<AuthFailure?>((f) => f, (_) => null);
    if (failure != null) {
      emit(ChatAuthState(status: ChatAuthStatus.failure, code: failure.code));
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
      // Codeless failure — pages fall back to the generic error line.
      emit(const ChatAuthState(status: ChatAuthStatus.failure));
    } else {
      emit(ChatAuthState(status: ChatAuthStatus.signedIn, identity: identity));
    }
  }

  Future<void> signOut() async {
    emit(state.copyWith(status: ChatAuthStatus.busy));
    await gateway.signOut();
    if (isClosed) return;
    emit(const ChatAuthState(status: ChatAuthStatus.signedOut));
  }
}
