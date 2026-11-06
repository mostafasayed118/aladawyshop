import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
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
import '../cubit/chat_session_controller.dart';
import '../widgets/chat_thread_view.dart';
import '../widgets/conversation_tile.dart';
import '../widgets/staff_queue_view.dart';

part 'chat_page_views.dart';

/// Chat tab (G4a gate + G4c inbox): the account gate + session surface. A
/// signed-in user sees their identity, the staff chip (when they hold an
/// admin/manager 'group' row), their conversation inbox and  for staff —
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
    // subscribes (goBranch builds the branch a frame later)  reconcile so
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
    // G4-HARDEN: the realtime lifecycle is the session controller's  the
    // page only sends the customer intent.
    final identity = sl<ChatAuthCubit>().state.identity;
    if (identity != null) {
      unawaited(sl<ChatSessionController>().startForCustomer(identity));
    }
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
              // G4-HARDEN: staff intent.
              unawaited(sl<ChatSessionController>().startForStaff());
            }
          },
          child: BlocConsumer<ChatAuthCubit, ChatAuthState>(
            listenWhen: (prev, next) => prev.status != next.status,
            listener: (context, state) {
              if (state.status == ChatAuthStatus.signedOut) {
                // Leftover session plumbing must not outlive the session.
                sl<StaffDirectoryCubit>().reset();
                // G4-HARDEN: teardown intent (token-fetch race guard lives in
                // the controller).
                unawaited(sl<ChatSessionController>().stop());
                // A sign-out performed ON this page: greet with the auth sheet.
                // (Startup bootstrap lands signed-out silently  the sheet is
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
                  const AdawyLoadingView(),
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

  @override
  void dispose() {
    // G4-HARDEN dispose intent: the page is leaving (IndexedStack teardown)
    //  the session controller tears the realtime session down.
    unawaited(sl<ChatSessionController>().stop());
    super.dispose();
  }
}
