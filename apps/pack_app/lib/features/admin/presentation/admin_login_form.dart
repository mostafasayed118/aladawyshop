import 'package:adawy_l10n/l10n_x.dart';
import 'package:flutter/material.dart';

/// Admin console login — email + password. Controllers, loading and error
/// state live in the parent; this widget only renders and reports submits.
class AdminLoginForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool loading;
  final String? authError;
  final bool networkError;
  final VoidCallback onSubmitted;

  const AdminLoginForm({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.loading,
    required this.onSubmitted,
    this.authError,
    this.networkError = false,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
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
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                textAlign: TextAlign.center,
                decoration: InputDecoration(labelText: str.packAdminEmailLabel),
                onSubmitted: (_) => onSubmitted(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 280,
              child: TextField(
                controller: passwordController,
                obscureText: true,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: str.packAdminPasswordLabel,
                  errorText: authError,
                ),
                onSubmitted: (_) => onSubmitted(),
              ),
            ),
            if (networkError) ...[
              const SizedBox(height: 12),
              Text(
                str.packAdminLoadError,
                style: tt.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: loading ? null : onSubmitted,
              child: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(str.packAdminSignIn),
            ),
          ],
        ),
      ),
    );
  }
}
