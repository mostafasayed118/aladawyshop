part of 'chat_page.dart';

class _ChatScaffold extends StatelessWidget {
  final Widget body;
  const _ChatScaffold({required this.body});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupNavChat),
      body: body,
    );
  }
}

class _SignedOutView extends StatelessWidget {
  final VoidCallback onLogin;
  final VoidCallback onSignup;
  final String? errorText;

  const _SignedOutView({
    required this.onLogin,
    required this.onSignup,
    this.errorText,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (errorText != null) ...[
          Text(
            errorText!,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.error),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 48),
        Icon(Icons.forum_outlined, size: 56, color: scheme.primary),
        const SizedBox(height: 24),
        Text(
          str.groupAuthSignedOutTitle,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          str.groupAuthSignedOutBody,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        FilledButton(onPressed: onLogin, child: Text(str.groupAuthLoginCta)),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: onSignup,
          child: Text(str.groupAuthCreateAccountCta),
        ),
      ],
    );
  }
}

class _VerifyEmailView extends StatelessWidget {
  final ChatAuthState state;
  const _VerifyEmailView({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 48),
        Icon(
          Icons.mark_email_unread_outlined,
          size: 56,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 24),
        Text(
          str.groupAuthVerifyTitle,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          str.groupAuthVerifyBody(state.pendingEmail ?? ''),
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        OutlinedButton(
          onPressed: () => sl<ChatAuthCubit>().signOut(),
          child: Text(str.groupAuthSignOut),
        ),
      ],
    );
  }
}

class _SignedInView extends StatelessWidget {
  final ChatIdentity identity;
  final bool busy;

  const _SignedInView({required this.identity, required this.busy});

  @override
  Widget build(BuildContext context) {
    // One inbox cubit for the whole signed-in surface: the conversation
    // list and the staff queue read the same cached rows.
    return BlocProvider(
      create: (_) => ChatInboxCubit(sl<ChatCache>())..load(),
      child: _SignedInBody(identity: identity, busy: busy),
    );
  }
}

class _SignedInBody extends StatelessWidget {
  final ChatIdentity identity;
  final bool busy;

  const _SignedInBody({required this.identity, required this.busy});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    // R1 pull-to-refresh: this body hosts the group app's two REMOTE-BACKED
    // lists (conversation inbox + staff queue — both read ChatInboxState),
    // so a pull re-reads them through the honest refresh() path. Bundled/
    // static screens (home, companies, catalog, search) SKIP the affordance
    // (shop skip-rule: only sync-backed lists get it — a refresh there is a
    // guaranteed no-op). AlwaysScrollable so a pull works even when the
    // content is shorter than the viewport.
    return RefreshIndicator(
      onRefresh: () => context.read<ChatInboxCubit>().refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                child: Text(chatAvatarInitial(identity)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      identity.displayName,
                      style: Theme.of(context).textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      identity.email,
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Staff chip — G4a scope 4 (StaffDirectory); the inbox consumes it
          // in G4c.
          BlocBuilder<StaffDirectoryCubit, StaffDirectoryState>(
            builder: (context, staff) {
              if (staff.status != StaffDirectoryStatus.ready ||
                  !staff.isStaff) {
                return const SizedBox.shrink();
              }
              return Align(
                alignment: AlignmentDirectional.centerStart,
                child: Chip(
                  avatar: Icon(
                    Icons.support_agent_rounded,
                    size: 18,
                    color: scheme.onPrimaryContainer,
                  ),
                  label: Text(str.groupAuthStaffChip),
                  visualDensity: VisualDensity.compact,
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            str.groupChatInboxTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          // Inbox (G4c read path): cached conversations; tap pushes the thread.
          const _InboxSection(),
          const SizedBox(height: 16),
          // Staff queue (G4c): RLS-mirrored subset, staff only.
          _StaffQueueSection(identity: identity),
          const SizedBox(height: 32),
          OutlinedButton(
            onPressed: busy ? null : () => sl<ChatAuthCubit>().signOut(),
            child: Text(str.groupAuthSignOut),
          ),
        ],
      ),
    );
  }
}

class _InboxSection extends StatelessWidget {
  const _InboxSection();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<ChatInboxCubit, ChatInboxState>(
      builder: (context, state) {
        return switch (state.status) {
          ChatInboxStatus.initial || ChatInboxStatus.loading => Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(str.groupChatInboxLoading),
            ),
          ),
          ChatInboxStatus.failure => Center(
            // R2 adoption: shared retry affordance (UI-KIT-R1) on the
            // chat.inbox_load_failed path — the exact code the cubit's
            // diagnostic log emits when the Drift cache read throws
            // (debug-only display). Retry re-enters the honest load().
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: AdawyErrorRetryRow(
                message: str.groupLoadError,
                actionLabel: str.commonRetry,
                onRetry: () => context.read<ChatInboxCubit>().load(),
                diagnosticCode: 'chat.inbox_load_failed',
              ),
            ),
          ),
          ChatInboxStatus.ready when state.conversations.isEmpty => Center(
            // R2 adoption: shared empty state (UI-KIT-R1) — existing group
            // getter + common CTA routed to the home tab (existing route,
            // tab switch = go — HARD RULE 3).
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: AdawyEmptyState(
                title: str.groupChatInboxEmpty,
                actionLabel: str.commonEmptyCta,
                onAction: () => context.go('/home'),
              ),
            ),
          ),
          _ =>
            // CHAT-INBOX-VIRTUALIZE: lazy build — the outer ListView stays the
            // pull-to-refresh scroll surface (drag test targets
            // byType(ListView).first).
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.conversations.length,
              itemBuilder: (_, i) {
                final c = state.conversations[i];
                return ConversationTile(
                  conversation: c,
                  preview: state.previews[c.id],
                  onTap: () => context.push('/chat/thread/${c.id}'),
                );
              },
            ),
        };
      },
    );
  }
}

class _StaffQueueSection extends StatelessWidget {
  final ChatIdentity identity;

  const _StaffQueueSection({required this.identity});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StaffDirectoryCubit, StaffDirectoryState>(
      builder: (context, staff) {
        if (staff.status != StaffDirectoryStatus.ready || !staff.isStaff) {
          return const SizedBox.shrink();
        }
        return BlocBuilder<ChatInboxCubit, ChatInboxState>(
          builder: (context, inbox) {
            if (inbox.status != ChatInboxStatus.ready) {
              return const SizedBox.shrink();
            }
            return StaffQueueView(
              conversations: inbox.conversations,
              previews: inbox.previews,
              userId: identity.userId,
              role: staff.role,
            );
          },
        );
      },
    );
  }
}
