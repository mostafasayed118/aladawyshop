import 'dart:async';
import 'dart:convert';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:shop_app/features/notifications/presentation/widgets/notifications_bell.dart';
import 'package:shop_app/features/sync/presentation/widgets/sync_banner.dart';
import 'package:shop_app/injection.dart';

/// Session reader result: whether a REAL Supabase session is stored and the
/// access token it carries (null for demo-gate / signed-out).
typedef ShopSessionReader = Future<({bool supabase, String? token})> Function();

/// NAV N3 branch 3: the minimal account tab — the signed-in identity or a
/// login CTA to the existing gate route. NO new settings features.
///
/// Login state reads the STORE (secure storage), not the root [AuthCubit]:
/// the gate cubit is a per-boot flow (state starts `initial` every launch),
/// while the persisted session kind + token are the durable truth. The
/// identity is decoded OFFLINE from the JWT's `email` claim (same technique
/// as `ShopAuthUid.uid` — no network, no round-trip); the token itself is
/// never logged.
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
  /// in [_load]). False = the register tile never renders — test harnesses
  /// register no [AuthRepository], desktop builds and fake seams fail closed.
  bool _passkeySupported = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final session = await (widget.sessionReader ?? _readSession)();
      if (!mounted) return;
      setState(() {
        _supabase = session.supabase;
        _email = session.supabase ? _decodeEmail(session.token) : null;
        _loading = false;
      });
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

  /// PASSKEY-AUTH support probe — the same expression the cubit reads, on
  /// the SAME sl-registered repository the login gate uses. Never throws,
  /// never hangs off Android/iOS (the real seam short-circuits to false).
  Future<bool> _passkeySupport() async {
    try {
      return await (sl<AuthRepository>().passkeys?.isSupported() ??
          Future.value(false));
    } catch (_) {
      return false;
    }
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

  /// PASSKEY-AUTH registration (signed-in surface). Plain await + snackbar
  /// — the page outlives the ceremony, so no controller/lifecycle concern.
  /// A user-cancelled ceremony is a SILENT bail-out by design (the user
  /// backed out — no confirmation, no error); every other failure speaks its
  /// stable code via the shared authError mapping.
  Future<void> _registerPasskey() async {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final r = await sl<AuthRepository>().registerPasskey();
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
      (_) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: scheme.surface,
          content: Text(
            str.accountPasskeyAdded,
            style: TextStyle(color: scheme.onSurface),
          ),
        ),
      ),
    );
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
                        if (_email != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            _email!,
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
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
                ],
              ),
            ),
    );
  }
}
