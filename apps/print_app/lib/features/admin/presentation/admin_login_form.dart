import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

import '../data/print_admin_auth.dart';

/// Admin console login — email + password. The form owns its controllers
/// (disposed here) and renders a TYPED error code localized (no backend
/// text); it only renders and reports submits.
class PrintAdminLoginForm extends StatefulWidget {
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
  State<PrintAdminLoginForm> createState() => _PrintAdminLoginFormState();
}

class _PrintAdminLoginFormState extends State<PrintAdminLoginForm> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() =>
      widget.onSubmitted(_emailController.text, _passwordController.text);

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final errorText = switch (widget.authErrorCode) {
      null => null,
      PrintAdminAuthErrorCode.invalidCredentials => str.authInvalidCredentials,
      PrintAdminAuthErrorCode.networkFallback => str.authNetworkFallback,
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.admin_panel_settings_outlined,
              size: 40,
              color: scheme.primary,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 280,
              child: TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: str.printAdminEmailLabel,
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 280,
              child: TextField(
                controller: _passwordController,
                obscureText: true,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: str.printAdminPasswordLabel,
                  errorText: errorText,
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            if (widget.networkError) ...[
              const SizedBox(height: 12),
              Text(
                str.printAdminLoadError,
                style: tt.bodySmall?.copyWith(color: scheme.error),
              ),
              if (widget.onRetry != null)
                TextButton.icon(
                  onPressed: widget.loading ? null : widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(str.commonRetry),
                ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: widget.loading ? null : _submit,
              child: widget.loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(str.printAdminSignIn),
            ),
          ],
        ),
      ),
    );
  }
}
