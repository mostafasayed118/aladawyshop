import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../injection.dart';
import '../cubit/chat_auth_cubit.dart';

/// Shared form chrome for the customer auth pages (G4a): centered narrow
/// column. Controllers + submit live in the page (AdminLoginForm pattern).
class AuthFormScaffold extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const AuthFormScaffold({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AdawyAppBar(title: title),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(icon, size: 40, color: scheme.primary),
                const SizedBox(height: 24),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Customer sign-in (G4a): email + password → real Supabase session. No OTP /
/// pattern / biometric layers — customers do not pass the 4-layer gate (an
/// optional app-lock may arrive in G5). The app-wide cubit comes from GetIt
/// (one session per app run).
class GroupLoginPage extends StatefulWidget {
  const GroupLoginPage({super.key});

  @override
  State<GroupLoginPage> createState() => _GroupLoginPageState();
}

class _GroupLoginPageState extends State<GroupLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    sl<ChatAuthCubit>().signIn(_email.text.trim(), _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocProvider.value(
      value: sl<ChatAuthCubit>(),
      child: BlocConsumer<ChatAuthCubit, ChatAuthState>(
        listener: (context, state) {
          if (state.status == ChatAuthStatus.signedIn && context.canPop()) {
            context.pop();
          }
        },
        builder: (context, state) {
          final busy = state.status == ChatAuthStatus.busy;
          return AuthFormScaffold(
            icon: Icons.chat_bubble_outline_rounded,
            title: str.groupAuthLoginTitle,
            children: [
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: str.groupAuthEmailLabel),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: str.groupAuthPasswordLabel,
                ),
                onSubmitted: (_) => _submit(),
              ),
              if (state.status == ChatAuthStatus.failure) ...[
                const SizedBox(height: 12),
                Text(
                  state.message ?? str.groupAuthGenericError,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy ? null : _submit,
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(str.groupAuthLoginCta),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.push('/auth/signup'),
                child: Text(str.groupAuthNoAccount),
              ),
            ],
          );
        },
      ),
    );
  }
}
