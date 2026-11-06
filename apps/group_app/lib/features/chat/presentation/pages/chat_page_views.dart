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
    // RESPONSIVE (2026-11-06): structural decision = WINDOW decision.
    // mobile  the historical single-column inbox (tap pushes the thread);
    // tablet/desktop  two panes: inbox list | live thread (no push).
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    if (window == WindowSize.mobile) {
      return _mobileBody(context);
    }
    return _wideBody(context);
  }

  /// Mobile: unchanged single-column inbox (tap pushes the thread route).
  Widget _mobileBody(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    // R1 pull-to-refresh: this body hosts the group app's two REMOTE-BACKED
    // lists (conversation inbox + staff queue  both read ChatInboxState),
    // so a pull re-reads them through the honest refresh() path. Bundled/
    // static screens (home, companies, catalog, search) SKIP the affordance
    // (shop skip-rule: only sync-backed lists get it  a refresh there is a
    // guaranteed no-op). AlwaysScrollable so a pull works even when the
    // content is shorter than the viewport.
    return RefreshIndicator(
      onRefresh: () => context.read<ChatInboxCubit>().refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          ChatIdentityHeader(identity: identity),
          const SizedBox(height: 8),
          // Staff chip  G4a scope 4 (StaffDirectory); the inbox consumes it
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

  /// Tablet/desktop: inbox list (left, fixed 360) + live thread pane
  /// (right). Selecting a row calls [ChatInboxCubit.select] instead of
  /// pushing a route, so the list stays visible while reading  the
  /// RESPONSIVE_STANDARD "list (radio check) + details side panel"
  /// posture pack's admin screens already use.
  Widget _wideBody(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return AdawyContentWidth(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 360,
            child: RefreshIndicator(
              onRefresh: () => context.read<ChatInboxCubit>().refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                children: [
                  ChatIdentityHeader(identity: identity),
                  const SizedBox(height: 8),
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
                  // Wide: a tap SELECTS (panel) instead of pushing a route.
                  _InboxSection(
                    onSelect: (id) => context.read<ChatInboxCubit>().select(id),
                  ),
                  const SizedBox(height: 16),
                  _StaffQueueSection(identity: identity),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => sl<ChatAuthCubit>().signOut(),
                    child: Text(str.groupAuthSignOut),
                  ),
                ],
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          const Expanded(child: _ThreadPane()),
        ],
      ),
    );
  }
}

/// Signed-in identity row (avatar + display name + email)  shared by the
/// mobile list and the wide left panel so the two never drift.
class ChatIdentityHeader extends StatelessWidget {
  final ChatIdentity identity;

  const ChatIdentityHeader({super.key, required this.identity});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(radius: 24, child: Text(chatAvatarInitial(identity))),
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
    );
  }
}

/// Tablet/desktop right pane: the selected conversation's thread, or the
/// pick prompt when nothing is selected yet. Rebuilt per selection id so
/// the realtime attach re-runs for the new thread.
class _ThreadPane extends StatelessWidget {
  const _ThreadPane();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<ChatInboxCubit, ChatInboxState>(
      builder: (context, state) {
        final id = state.selectedId;
        if (id == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                str.groupChatPickConversation,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          );
        }
        return _ThreadPaneBody(key: ValueKey(id), conversationId: id);
      },
    );
  }
}

/// Owns the per-thread realtime attach for the pane (the mobile page does
/// the same in its State; the pane has no page State of its own).
class _ThreadPaneBody extends StatefulWidget {
  final String conversationId;

  const _ThreadPaneBody({super.key, required this.conversationId});

  @override
  State<_ThreadPaneBody> createState() => _ThreadPaneBodyState();
}

class _ThreadPaneBodyState extends State<_ThreadPaneBody> {
  @override
  void initState() {
    super.initState();
    // Defer: the cubit must be resolved after the pane's own context mounts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_attach());
    });
  }

  Future<void> _attach() async {
    try {
      await context.read<ChatInboxCubit>().watchThread(
        sl<ChatRealtimeService>(),
      );
    } catch (_) {
      // No live feed  the cached thread still renders.
    }
  }

  @override
  Widget build(BuildContext context) =>
      ChatThreadView(conversationId: widget.conversationId);
}

class _InboxSection extends StatelessWidget {
  /// When non-null the wide layout is active: a tap SELECTS the row
  /// (two-pane) instead of pushing the thread route.
  final void Function(String conversationId)? onSelect;

  const _InboxSection({this.onSelect});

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
            // chat.inbox_load_failed path  the exact code the cubit's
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
            // R2 adoption: shared empty state (UI-KIT-R1)  existing group
            // getter + common CTA routed to the home tab (existing route,
            // tab switch = go  HARD RULE 3).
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
            // CHAT-INBOX-VIRTUALIZE: lazy build  the outer ListView stays the
            // pull-to-refresh scroll surface (drag test targets
            // byType(ListView).first).
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.conversations.length,
              itemBuilder: (_, i) {
                final c = state.conversations[i];
                final selected = state.selectedId == c.id;
                return Material(
                  // Radio-check posture on the wide layout: the open thread
                  // is visibly marked in the list (RESPONSIVE_STANDARD).
                  // Material (not DecoratedBox) so the tile's ink paints.
                  color: selected && onSelect != null
                      ? Theme.of(
                          context,
                        ).colorScheme.primaryContainer.withValues(alpha: 0.35)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: ConversationTile(
                    conversation: c,
                    preview: state.previews[c.id],
                    onTap: () {
                      final select = onSelect;
                      if (select != null) {
                        select(c.id);
                      } else {
                        context.push('/chat/thread/${c.id}');
                      }
                    },
                  ),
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
