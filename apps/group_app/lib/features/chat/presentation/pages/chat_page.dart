import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../injection.dart';
import '../../../auth/data/chat_auth_boundary.dart';
import '../../../auth/presentation/cubit/chat_auth_cubit.dart';
import '../../../auth/presentation/cubit/staff_directory_cubit.dart';
import '../../../../shared/widgets/auth_gate_sheet.dart';
import '../../data/chat_cache.dart';
import '../../data/realtime/chat_realtime_service.dart';
import '../cubit/chat_inbox_cubit.dart';
import '../widgets/conversation_tile.dart';
import '../widgets/staff_queue_view.dart';

/// Chat tab (G4a gate + G4c inbox): the account gate + session surface. A
/// signed-in user sees their identity, the staff chip (when they hold an
/// admin/manager 'group' row), their conversation inbox and — for staff —
/// the RLS-mirrored staff queue, while the realtime service feeds the local
/// cache in the background (customer feed on sign-in, staff feed as soon as
/// the staff directory confirms the role).
///
/// Signed-out user landing on the tab → bottom sheet with login/signup CTA
/// (G4a scope 3).
///
/// Avatar-initial policy (G4c cleanup): the display name's first character,
/// uppercased; an empty name falls back to the email's first character —
/// every signed-in identity carries an email, so the glyph is a real letter
/// (the old bare '?' placeholder is retired).
String chatAvatarInitial(ChatIdentity identity) {
  final name = identity.displayName;
  if (name.isNotEmpty) return name.characters.first.toUpperCase();
  final mail = identity.email;
  if (mail.isNotEmpty) return mail.characters.first.toUpperCase();
  return '?';
}

class GroupChatPage extends StatefulWidget {
  const GroupChatPage({super.key});

  @override
  State<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends State<GroupChatPage> {
  /// The page lives inside the shell's IndexedStack, so its listeners run
  /// even while another tab is on screen. The signed-out SHEET therefore
  /// belongs to two precise moments (never to startup bootstrap, which fires
  /// before any tab is visited): the shell's chat-tab tap (see
  /// build_group_router) and a sign-out performed on this page
  /// (_hadSession below).
  bool _hadSession = false;

  @override
  void initState() {
    super.initState();
    final cubit = sl<ChatAuthCubit>();
    // The shell's tab-tap bootstrap can emit signedIn BEFORE this page
    // subscribes (goBranch builds the branch a frame later) — reconcile so
    // the staff chip, realtime and the sign-out→sheet behavior all apply.
    if (cubit.state.status == ChatAuthStatus.signedIn) {
      _applySignedIn();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) cubit.bootstrap();
    });
  }

  void _applySignedIn() {
    _hadSession = true;
    sl<StaffDirectoryCubit>().load();
    unawaited(_startRealtime(sl<ChatAuthCubit>().state));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: sl<ChatAuthCubit>(),
      child: BlocProvider.value(
        value: sl<StaffDirectoryCubit>(),
        child: BlocListener<StaffDirectoryCubit, StaffDirectoryState>(
          listenWhen: (prev, next) => prev.status != next.status,
          listener: (context, staff) {
            if (staff.status == StaffDirectoryStatus.ready && staff.isStaff) {
              unawaited(_startStaffRealtime());
            }
          },
          child: BlocConsumer<ChatAuthCubit, ChatAuthState>(
          listenWhen: (prev, next) => prev.status != next.status,
          listener: (context, state) {
            if (state.status == ChatAuthStatus.signedOut) {
              // Leftover session plumbing must not outlive the session.
              sl<StaffDirectoryCubit>().reset();
              unawaited(sl<ChatRealtimeService>().stop());
              // A sign-out performed ON this page: greet with the auth sheet.
              // (Startup bootstrap lands signed-out silently — the sheet is
              // the shell's tab-tap moment.)
              if (_hadSession) {
                _hadSession = false;
                unawaited(showGroupAuthSheet(context));
              }
              return;
            }
            if (state.status == ChatAuthStatus.signedIn) {
              _applySignedIn();
            }
          },
          builder: (context, state) => _ChatScaffold(
            body: switch (state.status) {
              ChatAuthStatus.unknown || ChatAuthStatus.busy
                  when state.identity == null =>
                const Center(child: CircularProgressIndicator()),
              ChatAuthStatus.verifyEmail => _VerifyEmailView(state: state),
              ChatAuthStatus.signedIn when state.identity != null =>
                _SignedInView(
                  identity: state.identity!,
                  busy: state.status == ChatAuthStatus.busy,
                ),
              _ => _SignedOutView(
                onLogin: () => context.push('/auth/login'),
                onSignup: () => context.push('/auth/signup'),
                errorText: state.status == ChatAuthStatus.failure
                    ? chatAuthErrorText(context.str, state.code)
                    : null,
              ),
            },
          ),
        ),
      ),
      ),
    );
  }

  Future<void> _startRealtime(ChatAuthState state) async {
    final identity = state.identity;
    if (identity == null) return;
    final token = await sl<ChatAuthBoundary>().accessToken();
    // RACE GUARD (PACK-GROUP-VERIFY): the token fetch awaits — a sign-out
    // that landed meanwhile must not resurrect a subscription on a stale
    // JWT (stop() already tore the session plumbing down).
    final current = sl<ChatAuthCubit>().state;
    if (current.status == ChatAuthStatus.signedOut ||
        current.status == ChatAuthStatus.unknown ||
        current.identity == null) {
      return;
    }
    if (token == null || token.isEmpty) return;
    await sl<ChatRealtimeService>().startForCustomer(
      customerId: identity.userId,
      accessToken: token,
    );
  }

  /// The STAFF feed starts only once the staff directory confirms the role
  /// (it loads after sign-in) — the service is idempotent, so repeated
  /// readiness emissions never re-subscribe. RLS scopes what arrives; the
  /// queue view re-filters with `staffQueueVisible`. Same sign-out race
  /// guard as [_startRealtime] + a readiness re-check after the awaits.
  Future<void> _startStaffRealtime() async {
    final token = await sl<ChatAuthBoundary>().accessToken();
    final authed = sl<ChatAuthCubit>().state;
    final staff = sl<StaffDirectoryCubit>().state;
    if (authed.status == ChatAuthStatus.signedOut ||
        authed.status == ChatAuthStatus.unknown ||
        authed.identity == null) {
      return;
    }
    if (staff.status != StaffDirectoryStatus.ready || !staff.isStaff) return;
    if (token == null || token.isEmpty) return;
    await sl<ChatRealtimeService>().startForStaff(accessToken: token);
  }
}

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
    return ListView(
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
            if (staff.status != StaffDirectoryStatus.ready || !staff.isStaff) {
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
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(str.groupLoadError),
            ),
          ),
          ChatInboxStatus.ready when state.conversations.isEmpty => Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(str.groupChatInboxEmpty),
            ),
          ),
          _ => Column(
            children: [
              for (final c in state.conversations)
                ConversationTile(
                  conversation: c,
                  onTap: () => context.push('/chat/thread/${c.id}'),
                ),
            ],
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
              userId: identity.userId,
              role: staff.role,
            );
          },
        );
      },
    );
  }
}
