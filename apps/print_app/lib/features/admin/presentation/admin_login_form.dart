import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

import '../data/print_admin_auth.dart';

/// Admin console login — email + password. The form owns its controllers
/// (since DEDUP-B1 the controllers live in the shared
/// [AdminLoginFormView]) and renders a TYPED error code localized (no
/// backend text); it only renders and reports submits.
///
/// DEDUP-B1: thin wrapper over the shared view — the print labels are
/// injected and the typed-error → string mapping stays here (app typedef
/// of the shared admin auth error enum → the shared AppStrings getters).
class PrintAdminLoginForm extends StatelessWidget {
  final bool loading;

  /// Typed sign-in failure — mapped to the shared AppStrings getters below.
  final PrintAdminAuthErrorCode? authErrorCode;
  final bool networkError;

  /// R2 retry affordance: shown only while [networkError] is up — re-runs
  /// the failed quotes listload without credential re-entry (cubit
  /// [PrintAdminQuotesCubit.retryLoad]). Null = no retry button.
  final VoidCallback? onRetry;
  final void Function(String email, String password) onSubmitted;

  const PrintAdminLoginForm({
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
      PrintAdminAuthErrorCode.invalidCredentials => str.authInvalidCredentials,
      PrintAdminAuthErrorCode.networkFallback => str.authNetworkFallback,
    };
    return AdminLoginFormView(
      loading: loading,
      errorText: errorText,
      networkError: networkError,
      onRetry: onRetry,
      onSubmitted: onSubmitted,
      emailLabel: str.printAdminEmailLabel,
      passwordLabel: str.printAdminPasswordLabel,
      signInLabel: str.printAdminSignIn,
      networkErrorText: str.printAdminLoadError,
      retryLabel: str.commonRetry,
    );
  }
}
