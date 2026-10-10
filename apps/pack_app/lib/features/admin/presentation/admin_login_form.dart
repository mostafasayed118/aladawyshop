import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/pack_admin_auth.dart';

/// Admin console login — email + password. TASK T1/T3: the form owns its
/// controllers (since DEDUP-B1 the controllers live in the shared
/// [AdminLoginFormView]) and renders a TYPED error code localized (no
/// backend text); it only renders and reports submits.
///
/// DEDUP-B1: thin wrapper over the shared view — the pack labels are
/// injected and the typed-error → string mapping stays here (app typedef
/// of the shared admin auth error enum → the S-7 AppStrings getters).
class AdminLoginForm extends StatelessWidget {
  final bool loading;

  /// Typed sign-in failure — mapped to the S-7 AppStrings getters below.
  final PackAdminAuthErrorCode? authErrorCode;
  final bool networkError;

  /// R2 retry affordance: shown only while [networkError] is up — re-runs
  /// the failed quotes listload without credential re-entry (cubit
  /// [AdminQuotesCubit.retryLoad]). Null = no retry button.
  final VoidCallback? onRetry;
  final void Function(String email, String password) onSubmitted;

  const AdminLoginForm({
    super.key,
    required this.loading,
    required this.onSubmitted,
    this.authErrorCode,
    this.networkError = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final errorText = switch (authErrorCode) {
      null => null,
      PackAdminAuthErrorCode.invalidCredentials => str.authInvalidCredentials,
      PackAdminAuthErrorCode.networkFallback => str.authNetworkFallback,
    };
    return AdminLoginFormView(
      loading: loading,
      errorText: errorText,
      networkError: networkError,
      onRetry: onRetry,
      onSubmitted: onSubmitted,
      emailLabel: str.packAdminEmailLabel,
      passwordLabel: str.packAdminPasswordLabel,
      signInLabel: str.packAdminSignIn,
      networkErrorText: str.packAdminLoadError,
      retryLabel: str.commonRetry,
    );
  }
}
