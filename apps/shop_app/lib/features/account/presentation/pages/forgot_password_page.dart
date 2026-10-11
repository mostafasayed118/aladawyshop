import 'dart:async';

import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';

/// SHOP-W4B6 identity gate  per-file read of the SAME dart-define as
/// app.dart's `shopIdentity` (must mirror its defaultValue; a per-file const
/// avoids dragging the app/router import graph into every widget).
const bool _shopIdentity = bool.fromEnvironment(
  'SHOP_IDENTITY',
  defaultValue: true,
);

/// AUTH-CYCLE G3: the full forgot-password flow  email → 6-digit code →
/// new password  as ONE page with local step state (no pushed sub-routes).
///
/// The verify step persists the session DIRECTLY (a verified reset code IS
/// server auth  the owner-ratified bypass class), so after
/// [AuthRepository.completePasswordReset] the user is already signed in:
/// the page re-runs [AuthCubit.restore()] and the router gate (router.dart)
/// redirects home with go-semantics  Back can never return to /login.
/// Resend is throttled client-side (60s countdown, button disabled during
/// it). Every failure surfaces through the stable [AuthErrorCode] → localized
/// authError mapping; backend text never reaches the UI.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const _resendCooldown = Duration(seconds: 60);
  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _email = TextEditingController();
  final _code = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  int _step = 0;
  bool _busy = false;
  // P1: the 60s countdown ticks through a ValueNotifier — only the resend
  // button rebuilds per second (ValueListenableBuilder below), never the
  // whole page.
  final ValueNotifier<int> _resendLeft = ValueNotifier(0);
  Timer? _resendTimer;

  /// ACCOUNT-FULL degradation seam (mirrors AccountPage._tryRepo): a
  /// composition without an [AuthRepository] in `sl` degrades to null and
  /// every action fails closed with the localized error mapping.
  AuthRepository? _repo;

  @override
  void initState() {
    super.initState();
    try {
      _repo = sl<AuthRepository>();
    } catch (_) {
      _repo = null;
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _resendLeft.dispose();
    _email.dispose();
    _code.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _snack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  void _snackCode(AuthErrorCode code) => _snack(context.str.authError(code));

  void _startResendCooldown() {
    _resendTimer?.cancel();
    _resendLeft.value = _resendCooldown.inSeconds;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      // Notifier-only update: no setState, the page body never rebuilds.
      _resendLeft.value = _resendLeft.value - 1;
      if (_resendLeft.value <= 0) timer.cancel();
    });
  }

  /// Step 1 (and resend): the email-OTP send. One stable failure for every
  /// backend rejection (otpSendFailed)  the page also pre-checks the email
  /// shape client-side so a typo never burns a send.
  Future<void> _sendCode() async {
    if (_busy) return;
    final repo = _repo;
    // E7: a missing repository used to return silently — surface the
    // existing localized fallback instead (reused getter, never new copy).
    if (repo == null) {
      _snackCode(AuthErrorCode.otpSendFailed);
      return;
    }
    if (!_emailShape.hasMatch(_email.text.trim())) {
      _snack(context.str.invalidEmail);
      return;
    }
    setState(() => _busy = true);
    final r = await repo.requestPasswordReset(_email.text);
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.otpSendFailed),
      (_) {
        setState(() => _step = 1);
        _startResendCooldown();
      },
    );
  }

  /// Step 2: verify the emailed code  the session lands persisted HERE, so
  /// a wrong/expired code is the ONLY failure the user can hit (otpInvalid).
  Future<void> _verifyCode() async {
    if (_busy) return;
    final repo = _repo;
    // E7: same no-silent-return treatment with this step's own fallback.
    if (repo == null) {
      _snackCode(AuthErrorCode.otpInvalid);
      return;
    }
    setState(() => _busy = true);
    final r = await repo.verifyPasswordResetCode(
      _email.text.trim(),
      _code.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.otpInvalid),
      (_) => setState(() => _step = 2),
    );
  }

  /// Step 3: the password change itself (min-length guarded client-side,
  /// mirroring the account page's rule; the repo guards only the empty case).
  Future<void> _completeReset() async {
    if (_busy) return;
    final repo = _repo;
    // E7: same no-silent-return treatment with this step's own fallback.
    if (repo == null) {
      _snackCode(AuthErrorCode.accountUpdateFailed);
      return;
    }
    final str = context.str;
    if (_pass.text.length < 6) {
      _snack(str.passwordTooShort);
      return;
    }
    if (_confirm.text != _pass.text) {
      _snack(str.passwordMismatch);
      return;
    }
    setState(() => _busy = true);
    final r = await repo.completePasswordReset(_pass.text);
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      (f) => _snackCode(f.code ?? AuthErrorCode.accountUpdateFailed),
      (_) {
        _snack(str.changePasswordSuccess);
        // Session was persisted at the verify step  the cubit re-reads
        // storage and emits authenticated; the router gate lands /home
        // (go-semantics replacement: Back cannot return to /login).
        unawaited(context.read<AuthCubit>().restore());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    // SHOP-W4B6: the steps sit DIRECTLY on paper (no card) with the shell
    // gutter side padding  paper elsewhere per the handoff surfaces map.
    // Flag OFF = today's GlassCard + xl padding, byte-identical.
    final stepCard = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (_step) {
        0 => _emailStep(str, scheme, tt),
        1 => _codeStep(str, scheme, tt),
        _ => _newPasswordStep(str, scheme, tt),
      },
    );
    return Scaffold(
      appBar: AdawyAppBar(title: str.forgotPasswordTitle),
      body: SafeArea(
        child: ListView(
          padding: _shopIdentity
              ? EdgeInsets.fromLTRB(
                  ShopSpace.gutter(MediaQuery.sizeOf(context).width),
                  AppSpacing.xl,
                  ShopSpace.gutter(MediaQuery.sizeOf(context).width),
                  AppSpacing.xl,
                )
              : const EdgeInsets.all(AppSpacing.xl),
          children: [
            if (_shopIdentity) stepCard else GlassCard(highlight: true, child: stepCard),
          ],
        ),
      ),
    );
  }

  List<Widget> _emailStep(AppStrings str, ColorScheme scheme, TextTheme tt) => [
    Text(
      str.forgotPasswordTitle,
      // SHOP-W4B6: identity step title (18/600)  flag OFF = today's style.
      style: _shopIdentity
          ? _identityText(context, ShopSurface.of(context), 18, weight: FontWeight.w600)
          : tt.titleMedium,
    ),
    const SizedBox(height: AppSpacing.xs),
    Text(
      str.forgotPasswordEmailHint,
      style: _shopIdentity
          ? _identityText(
              context,
              ShopSurface.of(context),
              13,
              color: ShopSurface.of(context).inkMuted,
            )
          : tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
    ),
    const SizedBox(height: AppSpacing.lg),
    TextField(
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _sendCode(),
      decoration: _identityFieldDeco(
        context,
        InputDecoration(
          labelText: str.email,
          prefixIcon: const Icon(Icons.mail_rounded),
        ),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    FilledButton(
      onPressed: _busy ? null : _sendCode,
      style: _identityButtonStyle(),
      child: _busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(str.sendCode),
    ),
  ];

  List<Widget> _codeStep(AppStrings str, ColorScheme scheme, TextTheme tt) => [
    Text(
      str.forgotPasswordTitle,
      // SHOP-W4B6: identity step title (18/600)  flag OFF = today's style.
      style: _shopIdentity
          ? _identityText(context, ShopSurface.of(context), 18, weight: FontWeight.w600)
          : tt.titleMedium,
    ),
    const SizedBox(height: AppSpacing.lg),
    TextField(
      controller: _code,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _verifyCode(),
      decoration: _identityFieldDeco(
        context,
        InputDecoration(
          labelText: str.resetCodeHint,
          prefixIcon: const Icon(Icons.password_rounded),
        ),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    FilledButton(
      onPressed: _busy ? null : _verifyCode,
      style: _identityButtonStyle(),
      child: _busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(str.verifyCode),
    ),
    // Resend: throttled client-side  the button stays disabled for the
    // whole 60s window and its label counts down. P1: the countdown
    // rebuilds ONLY this button (ValueListenableBuilder), not the page.
    ValueListenableBuilder<int>(
      valueListenable: _resendLeft,
      builder: (_, left, _) => TextButton(
        onPressed: _busy || left > 0 ? null : _sendCode,
        child: Text(left > 0 ? str.resendIn(left) : str.resendCode),
      ),
    ),
  ];

  List<Widget> _newPasswordStep(AppStrings str, ColorScheme scheme, TextTheme tt) => [
    Text(
      str.newPasswordTitle,
      // SHOP-W4B6: identity step title (18/600)  flag OFF = today's style.
      style: _shopIdentity
          ? _identityText(context, ShopSurface.of(context), 18, weight: FontWeight.w600)
          : tt.titleMedium,
    ),
    const SizedBox(height: AppSpacing.lg),
    TextField(
      controller: _pass,
      obscureText: true,
      textInputAction: TextInputAction.next,
      decoration: _identityFieldDeco(
        context,
        InputDecoration(
          labelText: str.newPassword,
          prefixIcon: const Icon(Icons.lock_rounded),
        ),
      ),
    ),
    const SizedBox(height: AppSpacing.md),
    TextField(
      controller: _confirm,
      obscureText: true,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _completeReset(),
      decoration: _identityFieldDeco(
        context,
        InputDecoration(
          labelText: str.confirmPassword,
          prefixIcon: const Icon(Icons.lock_rounded),
        ),
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
    FilledButton(
      onPressed: _busy ? null : _completeReset,
      style: _identityButtonStyle(),
      child: _busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(str.changePasswordSave),
    ),
  ];
}

// ── SHOP-W4B6: identity helpers (SHOP_IDENTITY=true only) ──────────────────
// §7.4/§8 theme contract restated per-widget so the auth forms keep their
// identity geometry in non-theme harnesses too. Flag OFF every helper
// returns its input untouched (byte-identical).

/// SHOP-W4B6 identity text style  house twin of the W4B2/W4B3 helper.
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

/// Square 44 px field: 1 px lineControl border, 2 px ink focus.
InputDecoration _identityFieldDeco(BuildContext context, InputDecoration base) {
  if (!_shopIdentity) return base;
  final c = ShopSurface.of(context);
  OutlineInputBorder edge(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.zero,
    borderSide: BorderSide(color: color, width: width),
  );
  return base.copyWith(
    constraints: const BoxConstraints(minHeight: ShopSize.touchTarget),
    border: edge(c.lineControl, 1),
    enabledBorder: edge(c.lineControl, 1),
    focusedBorder: edge(c.ink, 2),
  );
}

/// Square 44 px primary button. Flag OFF = null (today's default style).
ButtonStyle? _identityButtonStyle() => _shopIdentity
    ? FilledButton.styleFrom(
        minimumSize: const Size(0, ShopSize.touchTarget),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      )
    : null;
