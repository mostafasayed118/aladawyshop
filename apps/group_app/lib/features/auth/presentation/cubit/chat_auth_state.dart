import 'package:adawy_auth/adawy_auth.dart' show AuthErrorCode;
import 'package:equatable/equatable.dart';

import '../../data/chat_auth_boundary.dart';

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
