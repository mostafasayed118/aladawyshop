import 'package:flutter/material.dart';

/// Admin console login — email + password. The view owns its controllers
/// (disposed here) and renders a PRE-MAPPED error string; it only renders
/// and reports submits.
///
/// Provenance (DEDUP-B1 2026-10-10): extracted from the byte-identical
/// pack/print admin clones (`AdminLoginForm`/`PrintAdminLoginForm`).
/// Strings stay caller-owned (HARD RULE 1): [errorText] is the caller's
/// mapping of its typed auth error code to the shared auth error getters,
/// and every label arrives injected.
class AdminLoginFormView extends StatefulWidget {
  final bool loading;

  /// Pre-mapped sign-in failure text — null = no error line.
  final String? errorText;
  final bool networkError;

  /// Localized load-failure copy shown while [networkError] is up.
  final String networkErrorText;

  /// Localized retry label (str.commonRetry in both current callers).
  final String retryLabel;

  /// R2 retry affordance: shown only while [networkError] is up — re-runs
  /// the failed quotes listload without credential re-entry. Null = no
  /// retry button.
  final VoidCallback? onRetry;
  final String emailLabel;
  final String passwordLabel;
  final String signInLabel;
  final void Function(String email, String password) onSubmitted;

  const AdminLoginFormView({
    super.key,
    required this.loading,
    required this.onSubmitted,
    required this.networkErrorText,
    required this.retryLabel,
    required this.emailLabel,
    required this.passwordLabel,
    required this.signInLabel,
    this.errorText,
    this.networkError = false,
    this.onRetry,
  });

  @override
  State<AdminLoginFormView> createState() => _AdminLoginFormViewState();
}

class _AdminLoginFormViewState extends State<AdminLoginFormView> {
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
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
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
                decoration: InputDecoration(labelText: widget.emailLabel),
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
                  labelText: widget.passwordLabel,
                  errorText: widget.errorText,
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            if (widget.networkError) ...[
              const SizedBox(height: 12),
              Text(
                widget.networkErrorText,
                style: tt.bodySmall?.copyWith(color: scheme.error),
              ),
              if (widget.onRetry != null)
                TextButton.icon(
                  onPressed: widget.loading ? null : widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(widget.retryLabel),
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
                  : Text(widget.signInLabel),
            ),
          ],
        ),
      ),
    );
  }
}
