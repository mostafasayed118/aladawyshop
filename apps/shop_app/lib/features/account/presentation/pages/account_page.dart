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
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/theme/theme_cubit.dart';

/// SHOP-W4B6 identity gate  per-file read of the SAME dart-define as
/// app.dart's `shopIdentity` (must mirror its defaultValue; a per-file const
/// avoids dragging the app/router import graph into every widget).
const bool _shopIdentity = bool.fromEnvironment(
  'SHOP_IDENTITY',
  defaultValue: true,
);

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
    return call.then(
      (r) => r.fold<GoTrueUser?>((_) => null, (user) => user),
    );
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
        SnackBar(
          content: Text(str.authError(AuthErrorCode.passkeyFailed)),
        ),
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
    if (saved == true) await _refreshAccount();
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
          // status/toggle lives here now  device-level control belongs
          // in the account page, not the catalog's vertical budget.
          // SHOP-W4B6: flag ON renders the website-identity hub instead
          // (same scroll/spacing skeleton, same order, same callbacks).
          : _shopIdentity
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

  // ── SHOP-W4B6: website-identity account hub (SHOP_IDENTITY=true only) ────
  // Handoff §9-16 + §8: a paper dashboard  square 1 px-line avatar tile,
  // display-family name with the muted email line and the spec-list
  // member-since row (label 13 muted · value mono 13, 1 px bottom rules),
  // then full-width 44 px action rows (1 px bottom rule, inkMuted icon,
  // direction-aware chevron) and the §8 empty-state anatomy for the
  // signed-out posture (64 px bordered square + 24 px inkFaint icon +
  // headline + large button). Every callback/condition/visibility gate is
  // the flag-off one verbatim  pixels only; sign-out stays under the sync
  // banner (same order).
  //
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
          value: '${createdAt.day}/${createdAt.month}/${createdAt.year}',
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

// ── SHOP-W4B6: identity leaf widgets + text helpers (SHOP_IDENTITY=true
// only; every colour reads the ambient paper surface tokens). ───────────────

/// SHOP-W4B6 identity text style  house twin of the W4B2/W4B3 helper:
/// the body family swaps with the language, mono = Geist Mono with tabular
/// LATIN digits, everything reads the surface ink roles.
TextStyle _identityText(
  BuildContext context,
  ShopSurfaceColors c,
  double size, {
  bool mono = false,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
}) => TextStyle(
  fontFamily: mono
      ? ShopFonts.mono
      : Directionality.of(context) == TextDirection.rtl
      ? ShopFonts.bodyArabic
      : ShopFonts.bodyLatin,
  fontSize: size,
  fontWeight: weight,
  height: height,
  fontFeatures: mono ? const [FontFeature.tabularFigures()] : null,
  color: color ?? c.ink,
);

/// §7.4: 44 px square primary button (the identity theme styles the theme's
/// buttons too  this keeps the geometry identical in non-theme harnesses).
/// Flag OFF = null (today's default style untouched).
ButtonStyle? _identityButtonStyle() => _shopIdentity
    ? FilledButton.styleFrom(
        minimumSize: const Size(0, ShopSize.touchTarget),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      )
    : null;

/// The 64 px square identity tile: the dashboard avatar (person glyph on the
/// paper surface) and, with [outline] set, the §8 empty-state square (1 px
/// `line` border, 24 px `inkFaint` icon).
class _IdentityAvatarTile extends StatelessWidget {
  final bool outline;

  const _IdentityAvatarTile({this.outline = false});

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(border: Border.all(color: c.line)),
      child: Icon(
        outline ? Icons.person_outline_rounded : Icons.person_rounded,
        size: 24,
        color: c.inkFaint,
      ),
    );
  }
}

/// §8 spec-list row: label (13, `inkMuted`) with the value (mono 13) at the
/// end, 12 px vertical padding, 1 px bottom rule.
class _IdentityDataRow extends StatelessWidget {
  final String label;
  final String value;

  const _IdentityDataRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: _identityText(context, c, 13, color: c.inkMuted),
            ),
          ),
          Text(value, style: _identityText(context, c, 13, mono: true)),
        ],
      ),
    );
  }
}

/// Full-width 44 px action row: 1 px bottom rule, `inkMuted` icon (the
/// destructive row recolors icon+label to `destructive`), 14/500 label and a
/// direction-aware chevron in `inkFaint`. The [onTap] closure is always the
/// caller's flag-off one.
class _IdentityActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  const _IdentityActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    final ink = destructive ? c.destructive : c.ink;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(
          children: [
            Icon(icon, size: ShopSize.icon, color: destructive ? c.destructive : c.inkMuted),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: _identityText(context, c, 14, weight: FontWeight.w500, color: ink),
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
              size: ShopSize.icon,
              color: c.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}

/// SHOP-D1: the tri-state theme switcher (system/light/dark)  the hub's
/// device-level preferences section, in the identity pixel language: a
/// muted 13 px section label over three square 44 px segments (1 px `line`
/// rules; the selected segment sits on `surfaceRaised` in `ink`, the rest
/// in `inkMuted`). Labels are the SHARED theme getters from
/// app_strings.dart (themeLabel/themeSystem/themeLight/themeDark  the D1
/// grant's copy already existed byte-identical in the base class, so
/// REUSED, nothing appended). The cubit read degrades silently when no
/// app-level provider exists (test harnesses)  the same posture as the
/// page's _signOut/_tryRepo seams; MaterialApp rebuilds the selection on
/// every flip through the watch subscription.
class _ThemeModeSwitcher extends StatelessWidget {
  const _ThemeModeSwitcher();

  @override
  Widget build(BuildContext context) {
    final ThemeCubit? cubit = _tryWatchThemeCubit(context);
    if (cubit == null) return const SizedBox.shrink();
    final c = ShopSurface.of(context);
    final str = context.str;
    final mode = cubit.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          str.themeLabel,
          style: _identityText(context, c, 13, color: c.inkMuted),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            _ThemeSegment(
              label: str.themeSystem,
              selected: mode == ThemeMode.system,
              onTap: () => cubit.set(ThemeMode.system),
            ),
            const SizedBox(width: AppSpacing.xs),
            _ThemeSegment(
              label: str.themeLight,
              selected: mode == ThemeMode.light,
              onTap: () => cubit.set(ThemeMode.light),
            ),
            const SizedBox(width: AppSpacing.xs),
            _ThemeSegment(
              label: str.themeDark,
              selected: mode == ThemeMode.dark,
              onTap: () => cubit.set(ThemeMode.dark),
            ),
          ],
        ),
      ],
    );
  }

  /// Degradation seam: the provider lookup must NEVER crash a composition
  /// that lacks it (account_hub_test's harnesses register only the
  /// bell/banner cubits)  no provider = the switcher stays hidden.
  /// Catching the lookup throw is safe: it fires before any dependency is
  /// registered on the element.
  ThemeCubit? _tryWatchThemeCubit(BuildContext context) {
    try {
      return context.watch<ThemeCubit>();
    } catch (_) {
      return null;
    }
  }
}

/// One square segment of [_ThemeModeSwitcher]: 44 px touch target, 1 px
/// rule border (raised on the selected side), 13 px label  selected reads
/// `ink` on `surfaceRaised`, unselected `inkMuted` on the page surface.
/// Every colour is a Shop slot (no hardcoded colours).
class _ThemeSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ShopSurface.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.surfaceRaised : null,
            border: Border.all(color: selected ? c.lineControl : c.line),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _identityText(
              context,
              c,
              13,
              weight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? c.ink : c.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
