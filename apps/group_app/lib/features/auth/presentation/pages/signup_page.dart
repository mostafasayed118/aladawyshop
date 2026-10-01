import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../injection.dart';
import '../cubit/chat_auth_cubit.dart';
import 'login_page.dart' show AuthFormScaffold;

/// Customer signup (G4a): display name + email + password. When the project
/// requires email confirmation the page flips to the verify-email state; with
/// auto-confirm a session lands and the page pops back to chat.
class GroupSignupPage extends StatefulWidget {
  const GroupSignupPage({super.key});

  @override
  State<GroupSignupPage> createState() => _GroupSignupPageState();
}

class _GroupSignupPageState extends State<GroupSignupPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    sl<ChatAuthCubit>().createAccount(
      _email.text.trim(),
      _password.text,
      _name.text.trim(),
    );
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
          if (state.status == ChatAuthStatus.verifyEmail) {
            return AuthFormScaffold(
              icon: Icons.mark_email_unread_outlined,
              title: str.groupAuthVerifyTitle,
              children: [
                Text(
                  str.groupAuthVerifyBody(
                    state.pendingEmail ?? _email.text.trim(),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: Text(str.groupNavChat),
                ),
              ],
            );
          }
          return AuthFormScaffold(
            icon: Icons.person_add_alt_1_outlined,
            title: str.groupAuthSignupTitle,
            children: [
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: str.groupAuthNameLabel),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: str.groupAuthEmailLabel),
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
                    : Text(str.groupAuthCreateAccountCta),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.push('/auth/login'),
                child: Text(str.groupAuthHaveAccount),
              ),
            ],
          );
        },
      ),
    );
  }
}
