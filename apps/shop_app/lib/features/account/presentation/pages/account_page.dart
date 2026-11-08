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
import 'package:shop_app/shared/shop_identity.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/theme_cubit.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

part 'account_identity.dart';

/// SHOP-W4B6 identity gate — canonical const in shared/shop_identity.dart
/// (leaf import, drags nothing).

/// Session reader result: whether a REAL Supabase session is stored and the
/// access token it carries (null for demo-gate / signed-out).
typedef ShopSessionReader = Future<({bool supabase, String? token})> Function();

/// ACCOUNT-FULL: the account tab as a HUB  identity header, profile
/// editing, passkey registration + management, password change and sign-out
/// around the existing SyncBanner.
///
/// Login state still reads the STORE (secure storage), not the root
/// [AuthCubit]: the gate cubit is a per-boot flow (state starts `initial`
/// every launch), while the persisted session kind + token are the durable
/// truth. The offline identity comes from the JWT's `email` claim (same
/// technique as `ShopAuthUid.uid`); the richer profile (display_name,
/// member-since) is a BEST-EFFORT `getUserAccount()` read  any failure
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
  /// in [_load]). False = the register/manage tiles never render  test
  /// harnesses register no [AuthRepository], desktop builds and fake seams
  /// fail closed.
  bool _passkeySupported = false;

  /// REVIEW-FIX (F8): the repository resolved ONCE per load  false when
  /// no [AuthRepository] is registered (degradation compositions), so the
  /// repo-dependent tiles (edit name / change password) hide instead of
  /// rendering tiles that can only ever fail.
  bool _hasRepo = false;

  /// ACCOUNT-FULL: the best-effort profile (null until a successful
  /// getUserAccount  email-only identity until then).
  GoTrueUser? _user;

  /// ACCOUNT-FULL degradation seam: EVERY new network/UI surface resolves
  /// the repository through here  a harness/composition without an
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
    // REVIEW-FIX (F8): repo presence is a synchronous sl lookup  capture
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
      // ACCOUNT-FULL: best-effort profile read  a failure (offline, no
      // repository) keeps the email-only identity silently; accountLoadFailed
      // is deliberately NOT surfaced as a blocking state on the hub.
      // P2: the profile GET and the passkey probe are independent — run them
      // CONCURRENTLY (Future.wait) instead of sequentially. Each arm guards
      // its own mounted/setState; the probe arm stays failure-proof through
      // _passkeySupport's own guards (a harness without AuthRepository
      // collapses to false, never into this catch).
      final pending = <Future<void>>[
        _passkeySupport().then((supported) {
          if (mounted) setState(() => _passkeySupported = supported);
        }),
      ];
      if (session.supabase) pending.add(_refreshAccount());
      await Future.wait(pending);
    } catch (_) {
      // Storage failure = signed-out posture (fail closed, CTA stays).
      if (!mounted) return;
      setState(() => _loading = false);
    }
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
    return call.then((r) => r.fold<GoTrueUser?>((_) => null, (user) => user));
  }

  /// PASSKEY-AUTH support probe  the same expression the cubit reads, on
  /// the SAME sl-registered repository the login gate uses. Never throws,
  /// never hangs off Android/iOS (the real seam short-circuits to false).
  Future<bool> _passkeySupport() async {
    try {
      final probe = _tryRepo(
        (repo) => repo.passkeys?.isSupported() ?? Future.value(false),
      );
      if (probe == null) return false;
      // REVIEW-FIX (F5): the AWAIT is inside the guard too  a seam that
      // throws asynchronously (not just the lookup) collapses to false,
      // making this "never throws" comment literally true.
      return await probe;
    } catch (_) {
      return false;
    }
  }

  /// PASSKEY-AUTH registration (signed-in surface). Plain await + snackbar
  ///  the page outlives the ceremony, so no controller/lifecycle concern.
  /// A user-cancelled ceremony is a SILENT bail-out by design (the user
  /// backed out  no confirmation, no error); every other failure speaks its
  /// stable code via the shared authError mapping.
  Future<void> _registerPasskey() async {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final call = _tryRepo((repo) => repo.registerPasskey());
    // E7: a missing repository used to return silently — surface the
    // existing passkeyFailed fallback instead (reused getter, never new
    // copy). The cancelled-ceremony silent bail-out below is unchanged.
    if (call == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(str.authError(AuthErrorCode.passkeyFailed))),
      );
      return;
    }
    final r = await call;
    if (!mounted) return;
    r.fold(
      (f) {
        if (f.code == AuthErrorCode.passkeyCancelled) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(str.authError(f.code ?? AuthErrorCode.passkeyFailed)),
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
        unawaited(_refreshAccount());
      },
    );
  }

  /// ACCOUNT-FULL: display-name edit  the dialog speaks through the same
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
    if (saved == true) {
      await _refreshAccount();
      // TOAST wave (2026-11-08): the dialog closes on success, so without a
      // confirmation the user cannot tell "saved" from "cancelled".
      if (mounted) {
        showAppToast(
          context,
          context.str.nameSaved,
          tone: AppToastTone.success,
        );
      }
    }
  }

  /// ACCOUNT-FULL: password change  validation (non-empty / >= 6 / match)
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

  /// ACCOUNT-FULL: sign-out  confirm first, then the app-level [AuthCubit]
  /// (verified: app.dart's BlocProvider sits ABOVE the router, so every
  /// route  shell branches included  reaches it with context.read).
  /// The listener swaps to the signed-out posture on `initial` (FCM
  /// unregister side); no navigation code here. A harness without the
  /// app-level provider degrades to a silent no-op.
  Future<void> _signOut() async {
    final confirmed = await showSignOutConfirmDialog(context);
    if (confirmed != true || !mounted) return;
    try {
      await context.read<AuthCubit>().logout();
    } catch (_) {
      return; // no app-level provider  nothing to sign out
    }
    // The store is now cleared: re-read the session so THIS mounted hub
    // flips to the signed-out posture (login CTA) without any navigation.
    if (mounted) unawaited(_load());
    // TOAST wave (2026-11-08): signing out used to be silent — the hub only
    // changed shape, which is easy to miss mid-scroll.
    if (mounted) {
      showAppToast(
        context,
        context.str.signedOutDone,
        tone: AppToastTone.success,
      );
    }
  }

  /// DELETE-ACCT-1: server-side account deletion  confirm first, then the
  /// app-level [AuthCubit] (the same instance the sign-out flow uses; the
  /// sl-guard mirrors it: no app-level provider = a silent no-op). The
  /// dialog hosts the destructive round-trip: failure keeps it open (the
  /// session stays KEPT by the cubit contract), success wipes the session
  /// and the initial emit drives the signed-out posture  no navigation
  /// code here, mirroring [_signOut].
  Future<void> _deleteAccount() async {
    try {
      final cubit = context.read<AuthCubit>();
      final confirmed = await showDeleteAccountConfirmDialog(
        context,
        onDelete: () async {
          final r = await cubit.deleteAccount();
          return r.fold((f) => f, (_) => null);
        },
      );
      if (confirmed != true || !mounted) return;
      // Success copy on the surface (same anatomy as the passkey-added
      // snackbar); the redirect to the signed-out posture proceeds around
      // it, then the hub re-reads its (now empty) session.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          content: Text(
            context.str.deleteAccountSuccess,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
      unawaited(_load());
    } catch (_) {
      return; // no app-level provider  nothing to delete
    }
  }

  Future<({bool supabase, String? token})> _readSession() async {
    final storage = sl<SecureStorageService>();
    return (
      supabase: await storage.isSupabaseSession(),
      token: await storage.token(),
    );
  }

  /// Offline JWT payload decode  reads ONLY the display `email` claim.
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
  /// the member-since line  manual d/M/y formatting, no intl dependency.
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
          '${MaterialLocalizations.of(context).formatShortDate(createdAt)}',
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
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        actions: const [NotificationsBell()],
      ),
      body: AdawyContentWidth(
        child: _loading
            ? const AdawyLoadingView()
            // SYNC-RELOCATED (owner ruling 2026-10-06): the sync
            // status/toggle lives here now  device-level control belongs
            // in the account page, not the catalog's vertical budget.
            // SHOP-W4B6: flag ON renders the website-identity hub instead
            // (same scroll/spacing skeleton, same order, same callbacks).
            : shopIdentity
            ? _identityBody(str)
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
                          // compositions)  a repo-less hub shows neither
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
                          // credentials  same visibility gate as register.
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
                          // PRIVACY-2: the shared privacy policy  no repo seam
                          // needed, so unlike the tiles above it needs no gate.
                          ListTile(
                            leading: Icon(
                              Icons.privacy_tip_outlined,
                              color: scheme.primary,
                            ),
                            title: Text(str.privacyTitle),
                            onTap: () => context.push('/privacy'),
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
                    // ACCOUNT-FULL: sign-out sits under the banner  the one
                    // destructive action separated from the management tiles.
                    if (_supabase)
                      ListTile(
                        leading: Icon(
                          Icons.logout_rounded,
                          color: scheme.error,
                        ),
                        title: Text(
                          str.signOut,
                          style: TextStyle(color: scheme.error),
                        ),
                        onTap: _signOut,
                      ),
                    // DELETE-ACCT-1: the destructive danger zone  deletion is
                    // repo-dependent (server round-trip), so the same F8
                    // repo gate as the edit-name/password tiles applies, and
                    // demo postures never render it.
                    if (_supabase && _hasRepo)
                      ListTile(
                        leading: Icon(
                          Icons.delete_forever_rounded,
                          color: scheme.error,
                        ),
                        title: Text(
                          str.deleteAccount,
                          style: TextStyle(color: scheme.error),
                        ),
                        onTap: _deleteAccount,
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  // SHOP-W4B6: website-identity hub.
  // MISSING LABELS (frozen l10n): the §8 empty-state "muted sentence" has no
  // shop-appropriate getter (groupAuthSignedOutBody speaks to the group
  // chat)  skipped; headline + CTA reuse loginTitle/loginCta.
  Widget _identityBody(AppStrings str) {
    final c = ShopSurface.of(context);
    final gutter = ShopSpace.gutter(MediaQuery.sizeOf(context).width);
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.xl),
          if (_supabase)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _IdentityAvatarTile(),
                  ..._identityHeader(str, c),
                  // Same gates/order as the flag-off tiles (REVIEW-FIX F8
                  // + PASSKEY-AUTH visibility)  pixels only.
                  if (_supabase && _hasRepo)
                    _IdentityActionRow(
                      icon: Icons.edit_rounded,
                      label: str.editName,
                      onTap: _editName,
                    ),
                  if (_passkeySupported)
                    _IdentityActionRow(
                      icon: Icons.fingerprint_rounded,
                      label: str.accountAddPasskey,
                      onTap: _registerPasskey,
                    ),
                  if (_passkeySupported)
                    _IdentityActionRow(
                      icon: Icons.fingerprint_outlined,
                      label: str.myPasskeys,
                      onTap: () => context.push('/account/passkeys'),
                    ),
                  if (_supabase && _hasRepo)
                    _IdentityActionRow(
                      icon: Icons.lock_outline_rounded,
                      label: str.changePassword,
                      onTap: _changePassword,
                    ),
                  // PRIVACY-2: the shared privacy policy — no repo seam
                  // needed, so unlike the tiles above it needs no gate.
                  // Mirrors the flag-off tile: same icon/label/onTap.
                  _IdentityActionRow(
                    icon: Icons.privacy_tip_outlined,
                    label: str.privacyTitle,
                    onTap: () => context.push('/privacy'),
                  ),
                  // SHOP-F2: the identity About page  the hub body IS the
                  // flag-ON branch, so the row needs no flag read of its
                  // own (flag OFF renders the other body: no entry).
                  _IdentityActionRow(
                    icon: Icons.info_outline_rounded,
                    label: str.aboutNav,
                    onTap: () => context.push('/home/about'),
                  ),
                ],
              ),
            )
          else
            _identityEmptyState(str, c),
          // SHOP-D1: the tri-state theme switcher  a device-level control
          // (same ownership ruling as the sync toggle), so it renders in
          // BOTH postures; a composition without the app-level ThemeCubit
          // (test harnesses) hides it  the page's silent-degradation
          // posture (cf. _signOut/_tryRepo).
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: const _ThemeModeSwitcher(),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: SyncBanner(),
          ),
          // Same placement as the flag-off tile: under the banner.
          if (_supabase)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: _IdentityActionRow(
                icon: Icons.logout_rounded,
                label: str.signOut,
                destructive: true,
                onTap: _signOut,
              ),
            ),
          // DELETE-ACCT-1: the danger-zone row in the identity pixel
          // language (same F8 repo gate as the flag-off branch).
          if (_supabase && _hasRepo)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: _IdentityActionRow(
                icon: Icons.delete_forever_rounded,
                label: str.deleteAccount,
                destructive: true,
                onTap: _deleteAccount,
              ),
            ),
        ],
      ),
    );
  }

  /// Identity header lines  the SAME data conditions as [_identityLines]
  /// (profile name → email title; email line only under a name title;
  /// member-since only when the profile read succeeded) in the identity
  /// pixel language.
  List<Widget> _identityHeader(AppStrings str, ShopSurfaceColors c) {
    final name = _user?.displayName;
    final title = name != null && name.isNotEmpty ? name : _email;
    final lines = <Widget>[];
    if (title != null) {
      lines.add(
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: _identityText(context, c, 20, weight: FontWeight.w700),
          ),
        ),
      );
    }
    if (title != _email && _email != null) {
      lines.add(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            _email!,
            textAlign: TextAlign.center,
            style: _identityText(context, c, 14, color: c.inkMuted),
          ),
        ),
      );
    }
    final createdAt = _user?.createdAt;
    if (createdAt != null) {
      lines.add(
        _IdentityDataRow(
          label: str.memberSince,
          value: formatDateDmy(createdAt),
        ),
      );
    }
    return lines;
  }

  /// §8 empty-state anatomy: centred 64 px bordered square with a 24 px
  /// inkFaint icon, the headline, then the large (44 px, full-width)
  /// primary button. The muted sentence is skipped (MISSING LABELS above).
  Widget _identityEmptyState(AppStrings str, ShopSurfaceColors c) {
    final gutter = ShopSpace.gutter(MediaQuery.sizeOf(context).width);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _IdentityAvatarTile(outline: true),
          const SizedBox(height: AppSpacing.lg),
          Text(
            str.loginTitle,
            textAlign: TextAlign.center,
            style: _identityText(context, c, 22, weight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => context.push('/login'),
              style: _identityButtonStyle(),
              child: Text(str.loginCta),
            ),
          ),
        ],
      ),
    );
  }
}

// B2: identity leaf widgets + text helpers live in account_identity.dart
// (part of this library) — pure verbatim move, zero logic change.
