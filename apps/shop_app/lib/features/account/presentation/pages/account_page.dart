import 'dart:async';
import 'dart:convert';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/account/presentation/pages/account_dialogs.dart';
import 'package:shop_app/features/notifications/presentation/widgets/notifications_bell.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/injection.dart';

/// Session reader result: whether a REAL Supabase session is stored and the
/// access token it carries (null for demo-gate / signed-out).
typedef ShopSessionReader = Future<({bool supabase, String? token})> Function();

/// ACCOUNT-FULL: the account tab as a HUB — identity header, profile
/// editing, passkey registration + management, password change and sign-out
/// around the existing SyncBanner.
///
/// Login state still reads the STORE (secure storage), not the root
/// [AuthCubit]: the gate cubit is a per-boot flow (state starts `initial`
/// every launch), while the persisted session kind + token are the durable
/// truth. The offline identity comes from the JWT's `email` claim (same
/// technique as `ShopAuthUid.uid`); the richer profile (display_name,
/// member-since) is a BEST-EFFORT `getUserAccount()` read — any failure
/// (offline, absent repository) silently keeps the email-only identity.
class AccountPage extends StatefulWidget {
  /// Test seam (house B4b-3 pattern): overrides the session read; null =
  /// production (secure storage via [sl]).
  final ShopSessionReader? sessionReader;

  const AccountPage({super.key, this.sessionReader});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  bool _loading = true;
  bool _supabase = false;
  String? _email;

  /// PASSKEY-AUTH: the device seam reported support (probed ONCE per mount
  /// in [_load]). False = the register/manage tiles never render — test
  /// harnesses register no [AuthRepository], desktop builds and fake seams
  /// fail closed.
  bool _passkeySupported = false;

  /// REVIEW-FIX (F8): the repository resolved ONCE per load — false when
  /// no [AuthRepository] is registered (degradation compositions), so the
  /// repo-dependent tiles (edit name / change password) hide instead of
  /// rendering tiles that can only ever fail.
  bool _hasRepo = false;

  /// ACCOUNT-FULL: the best-effort profile (null until a successful
  /// getUserAccount — email-only identity until then).
  GoTrueUser? _user;

  /// ACCOUNT-FULL degradation seam: EVERY new network/UI surface resolves
  /// the repository through here — a harness/composition without an
  /// [AuthRepository] in `sl` (and any lookup throw) degrades to null and
  /// every caller falls back to the pre-account behavior (tile hidden,
  /// silent no-op, or a localized failure). Mirrors the old catch-guarded
  /// `_passkeySupport()` posture.
  T? _tryRepo<T>(T Function(AuthRepository repo) read) {
    try {
      return read(sl<AuthRepository>());
    } catch (_) {
      return null;
    }
  }

  /// The stand-in result when no repository exists: the shared stable
  /// account-update failure (localized by the dialogs' authError mapping).
  AuthFailure? _absentRepoFailure() => const AuthFailure(
    'auth.account_update_failed',
    code: AuthErrorCode.accountUpdateFailed,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    // REVIEW-FIX (F8): repo presence is a synchronous sl lookup — capture
    // it once, before the async session read, for the tile gates below.
    _hasRepo = _tryRepo((r) => true) ?? false;
    try {
      final session = await (widget.sessionReader ?? _readSession)();
      if (!mounted) return;
      setState(() {
        _supabase = session.supabase;
        _email = session.supabase ? _decodeEmail(session.token) : null;
        _loading = false;
      });
      // ACCOUNT-FULL: best-effort profile read — a failure (offline, no
      // repository) keeps the email-only identity silently; accountLoadFailed
      // is deliberately NOT surfaced as a blocking state on the hub.
      if (session.supabase) await _refreshAccount();
    } catch (_) {
      // Storage failure = signed-out posture (fail closed, CTA stays).
      if (!mounted) return;
      setState(() => _loading = false);
    }
    // Guarded SEPARATELY from the session read: several harnesses register
    // no AuthRepository at all, so a bare sl<> lookup throwing into the
    // catch above would corrupt the signed-in posture. Every failure path
    // here (lookup throw, null seam, probe throw) collapses to false.
    final supported = await _passkeySupport();
    if (!mounted) return;
    setState(() => _passkeySupported = supported);
  }

  /// ACCOUNT-FULL profile re-read (page load + after a name save). Silent
  /// on every failure path.
  Future<void> _refreshAccount() async {
    final user = await _fetchAccount();
    if (!mounted || user == null) return;
    setState(() => _user = user);
  }

  Future<GoTrueUser?> _fetchAccount() {
    final call = _tryRepo((repo) => repo.getUserAccount());
    if (call == null) return Future.value();
    return call.then(
      (r) => r.fold<GoTrueUser?>((_) => null, (user) => user),
    );
  }

  /// PASSKEY-AUTH support probe — the same expression the cubit reads, on
  /// the SAME sl-registered repository the login gate uses. Never throws,
  /// never hangs off Android/iOS (the real seam short-circuits to false).
  Future<bool> _passkeySupport() async {
    try {
      final probe = _tryRepo(
        (repo) => repo.passkeys?.isSupported() ?? Future.value(false),
      );
      if (probe == null) return false;
      // REVIEW-FIX (F5): the AWAIT is inside the guard too — a seam that
      // throws asynchronously (not just the lookup) collapses to false,
      // making this "never throws" comment literally true.
      return await probe;
    } catch (_) {
      return false;
    }
  }

  /// PASSKEY-AUTH registration (signed-in surface). Plain await + snackbar
  /// — the page outlives the ceremony, so no controller/lifecycle concern.
  /// A user-cancelled ceremony is a SILENT bail-out by design (the user
  /// backed out — no confirmation, no error); every other failure speaks its
  /// stable code via the shared authError mapping.
  Future<void> _registerPasskey() async {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final call = _tryRepo((repo) => repo.registerPasskey());
    if (call == null) return;
    final r = await call;
    if (!mounted) return;
    r.fold(
      (f) {
        if (f.code == AuthErrorCode.passkeyCancelled) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              str.authError(f.code ?? AuthErrorCode.passkeyFailed),
            ),
          ),
        );
      },
      (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: scheme.surface,
            content: Text(
              str.accountPasskeyAdded,
              style: TextStyle(color: scheme.onSurface),
            ),
          ),
        );
        // A fresh credential should appear in "my passkeys" too.
        unawaited(_refreshAccount());
      },
    );
  }

  /// ACCOUNT-FULL: display-name edit — the dialog speaks through the same
  /// guarded seam; a saved name refreshes the profile afterwards.
  Future<void> _editName() async {
    final saved = await showEditNameDialog(
      context,
      initial: _user?.displayName,
      onSave: (name) async {
        final call = _tryRepo((repo) => repo.updateDisplayName(name));
        if (call == null) return _absentRepoFailure();
        return (await call).fold((f) => f, (_) => null);
      },
    );
    if (saved == true) await _refreshAccount();
  }

  /// ACCOUNT-FULL: password change — validation (non-empty / >= 6 / match)
  /// lives in the dialog; the repo guards the empty case client-side.
  Future<void> _changePassword() async {
    await showChangePasswordDialog(
      context,
      onSave: (newPassword) async {
        final call = _tryRepo((repo) => repo.updatePassword(newPassword));
        if (call == null) return _absentRepoFailure();
        return (await call).fold((f) => f, (_) => null);
      },
    );
  }

  /// ACCOUNT-FULL: sign-out — confirm first, then the app-level [AuthCubit]
  /// (verified: app.dart's BlocProvider sits ABOVE the router, so every
  /// route — shell branches included — reaches it with context.read).
  /// The listener swaps to the signed-out posture on `initial` (FCM
  /// unregister side); no navigation code here. A harness without the
  /// app-level provider degrades to a silent no-op.
  Future<void> _signOut() async {
    final confirmed = await showSignOutConfirmDialog(context);
    if (confirmed != true || !mounted) return;
    try {
      await context.read<AuthCubit>().logout();
    } catch (_) {
      return; // no app-level provider — nothing to sign out
    }
    // The store is now cleared: re-read the session so THIS mounted hub
    // flips to the signed-out posture (login CTA) without any navigation.
    if (mounted) unawaited(_load());
  }

  Future<({bool supabase, String? token})> _readSession() async {
    final storage = sl<SecureStorageService>();
    return (
      supabase: await storage.isSupabaseSession(),
      token: await storage.token(),
    );
  }

  /// Offline JWT payload decode — reads ONLY the display `email` claim.
  /// Never throws; never logs the token.
  String? _decodeEmail(String? token) {
    if (token == null) return null;
    try {
      final parts = token.split('.');
      if (parts.length < 2) return null;
      final payload =
          jsonDecode(
                utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
              )
              as Map;
      final email = payload['email'];
      return email is String && email.isNotEmpty ? email : null;
    } catch (_) {
      return null;
    }
  }

  /// Identity header: display_name (profile truth) falling back to the
  /// decoded email, then the email line (when a name shows above it), then
  /// the member-since line — manual d/M/y formatting, no intl dependency.
  List<Widget> _identityLines(AppStrings str) {
    final name = _user?.displayName;
    final title = name != null && name.isNotEmpty ? name : _email;
    final lines = <Widget>[];
    if (title != null) {
      lines.add(
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
      );
    }
    if (title != _email && _email != null) {
      lines.add(
        Text(
          _email!,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      );
    }
    final createdAt = _user?.createdAt;
    if (createdAt != null) {
      lines.add(
        Text(
          '${str.memberSince} '
          '${createdAt.day}/${createdAt.month}/${createdAt.year}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      // NOTIF N-UI: the shared bell (cubit provided above the router).
      appBar: AdawyAppBar(
        title: str.shopNavAccount,
        actions: const [NotificationsBell()],
      ),
      body: _loading
          ? const CircularProgressIndicator()
          // SYNC-RELOCATED (owner ruling 2026-10-06): the sync
          // status/toggle lives here now — device-level control belongs
          // in the account page, not the catalog's vertical budget.
          : SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: AppSpacing.xl),
                  if (_supabase)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: scheme.primaryContainer,
                          foregroundColor: scheme.onPrimaryContainer,
                          child: const Icon(Icons.person_rounded, size: 32),
                        ),
                        ..._identityLines(str),
                        // REVIEW-FIX (F8): repo-dependent tiles hide when
                        // no AuthRepository is registered (degradation
                        // compositions) — a repo-less hub shows neither
                        // instead of tiles that always fail.
                        if (_supabase && _hasRepo)
                          ListTile(
                            leading: Icon(
                              Icons.edit_rounded,
                              color: scheme.primary,
                            ),
                            title: Text(str.editName),
                            onTap: _editName,
                          ),
                        // PASSKEY-AUTH: register the device credential for
                        // THIS session (GoTrue rejects demo/anon tokens —
                        // a session-less tap speaks passkeyFailed). Hidden
                        // entirely when the seam is absent/unsupported.
                        if (_passkeySupported)
                          ListTile(
                            leading: Icon(
                              Icons.fingerprint_rounded,
                              color: scheme.primary,
                            ),
                            title: Text(str.accountAddPasskey),
                            onTap: _registerPasskey,
                          ),
                        // ACCOUNT-FULL: management page for the enrolled
                        // credentials — same visibility gate as register.
                        if (_passkeySupported)
                          ListTile(
                            leading: Icon(
                              Icons.fingerprint_outlined,
                              color: scheme.primary,
                            ),
                            title: Text(str.myPasskeys),
                            onTap: () => context.push('/account/passkeys'),
                          ),
                        // REVIEW-FIX (F8): same repo gate as edit-name.
                        if (_supabase && _hasRepo)
                          ListTile(
                            leading: Icon(
                              Icons.lock_outline_rounded,
                              color: scheme.primary,
                            ),
                            title: Text(str.changePassword),
                            onTap: _changePassword,
                          ),
                      ],
                    )
                  else
                    AdawyEmptyState(
                      icon: Icons.person_outline_rounded,
                      title: str.loginTitle,
                      actionLabel: str.loginCta,
                      onAction: () => context.push('/login'),
                    ),
                  const SizedBox(height: AppSpacing.xl),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                    child: SyncBanner(),
                  ),
                  // ACCOUNT-FULL: sign-out sits under the banner — the one
                  // destructive action separated from the management tiles.
                  if (_supabase)
                    ListTile(
                      leading: Icon(Icons.logout_rounded, color: scheme.error),
                      title: Text(
                        str.signOut,
                        style: TextStyle(color: scheme.error),
                      ),
                      onTap: _signOut,
                    ),
                ],
              ),
            ),
    );
  }
}
