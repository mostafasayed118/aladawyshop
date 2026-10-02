import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../cubit/contact_cubit.dart';
import 'contact_success_view.dart';

/// Contact tab — a short message form (mirror of the site's contact page):
/// name/email/phone gated by the same client rules as the wizard's contact
/// step, one submit that lands on the in-tab success view (view swap, not a
/// pushed route — see the quote flow's approved deviation).
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AdawyAppBar(title: context.str.packNavContact),
      body: BlocBuilder<ContactCubit, ContactState>(
        builder: (context, state) => state.isDone
            ? ContactSuccessView(
                reference: state.submittedRef!,
                onNewMessage: () =>
                    context.read<ContactCubit>().startNewMessage(),
                onHome: () => context.go('/home'),
              )
            : _ContactForm(state: state),
      ),
    );
  }
}

class _ContactForm extends StatelessWidget {
  final ContactState state;

  const _ContactForm({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ContactCubit>();
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        // Desktop panes get wide — cap the form column like the wizard.
        child: AdawyContentWidth(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(str.packContactHeading, style: tt.headlineSmall),
              const SizedBox(height: 4),
              Text(
                str.packContactHeadingSub,
                style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              _ContactField(
                label: str.packContactFieldName,
                value: state.message.name,
                onChanged: cubit.updateName,
              ),
              const SizedBox(height: 12),
              _ContactField(
                label: str.packContactFieldEmail,
                value: state.message.email,
                keyboardType: TextInputType.emailAddress,
                onChanged: cubit.updateEmail,
              ),
              const SizedBox(height: 12),
              _ContactField(
                label: str.packContactFieldPhone,
                value: state.message.phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                onChanged: cubit.updatePhone,
              ),
              const SizedBox(height: 12),
              _ContactField(
                label: str.packContactFieldMessage,
                value: state.message.message,
                maxLines: 4,
                onChanged: cubit.updateMessageText,
              ),
              if (state.failure != null) ...[
                const SizedBox(height: 8),
                Text(
                  str.packContactError,
                  style: tt.bodySmall?.copyWith(color: scheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: state.canSubmit && !state.isSubmitting
                    ? cubit.submit
                    : null,
                child: state.isSubmitting
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(str.packContactSending),
                        ],
                      )
                    : Text(str.packContactSendCta),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final int maxLines;
  final TextDirection? textDirection;

  const _ContactField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.keyboardType,
    this.maxLines = 1,
    this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      onChanged: onChanged,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textDirection: textDirection,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
