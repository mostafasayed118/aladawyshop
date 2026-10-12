import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/quote/domain/quote_tier.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';

/// CATALOG-UX round 4: barcode scan is a SESSION, not a hand-off  a code
/// resolves against the shelf and lands in the cart directly (at the item's
/// [Product.minQty] floor), the camera keeps rolling for the next item, and
/// the session ends with «العرض» (to the quote) or a back.
///
/// The [scannerBuilder] seam mirrors the voice recognizer pattern (T3): the
/// real camera view is the production default, while tests inject a fake so
/// the suite never touches a platform channel.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, this.scannerBuilder, this.coachMarkStore});

  /// Injectable for widget tests; null = the real [MobileScanner] view.
  final Widget Function(void Function(String code) onCode)? scannerBuilder;

  /// CATALOG-UX round 5: coach-mark store override for tests; null = the
  /// SharedPreferences default (same contract as the catalog's marks).
  final CoachMarkStore? coachMarkStore;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  // Lazily created ONLY when the real camera view builds  with an injected
  // scannerBuilder (tests) the controller never exists, so no plugin channel
  // is ever touched. The torch toggle is a no-op without it.
  MobileScannerController? _controller;
  bool _torchOn = false;

  /// Last session feedback strip (added / unknown code)  null hides it.
  ({String text, bool ok})? _strip;

  MobileScannerController get _realController =>
      _controller ??= MobileScannerController();

  /// FIX-WAVE E-2: the camera re-reports the same code on every capture
  /// while the worker holds the box steady — one deliberate scan, many
  /// onDetect calls. The last value + timestamp dedupe the repeats: the
  /// SAME code inside [_scanCooldownMs] is ignored; a different code (or a
  /// later, deliberate re-scan) always lands. Manual entry stays unguarded
  /// (a human retyping is deliberate, not a camera repeat).
  static const int _scanCooldownMs = 800;
  String? _lastScanValue;
  DateTime? _lastScanAt;

  void _onCameraCode(String code) {
    final now = DateTime.now();
    final last = _lastScanAt;
    if (code == _lastScanValue &&
        last != null &&
        now.difference(last).inMilliseconds < _scanCooldownMs) {
      return;
    }
    _lastScanValue = code;
    _lastScanAt = now;
    unawaited(_onCode(code));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null) return;
    try {
      await c.toggleTorch();
      if (!mounted) return;
      setState(() => _torchOn = !_torchOn);
    } on Exception {
      // Torch unsupported on this device  the strip stays honest (nothing
      // breaks; the icon simply never lights up).
    }
  }

  /// CATALOG-UX round 7: manual code entry  the scratched-barcode
  /// fallback. Feeds the SAME _onCode path (floors, haptics, strip), so a
  /// damaged label behaves exactly like a clean scan. Always available —
  /// the camera being dead must not lock the worker out.
  ///
  /// FIX-WAVE P-1: the dialog is a private StatefulWidget that OWNS its
  /// TextEditingController (disposed in its State.dispose, after the route
  /// fully unmounts) — the opener-side try/finally dispose would fire at
  /// pop START, while the exiting TextField still holds the controller
  /// (the bisect-proven dispose-while-mounted race, edit-sheet lesson).
  Future<void> _manualEntry() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualEntryDialog(),
    );
    final trimmed = code?.trim() ?? '';
    if (trimmed.isEmpty) return;
    await _onCode(trimmed);
  }

  Future<void> _onCode(String code) async {
    if (!mounted) return;
    final p = await context.read<CatalogCubit>().byCode(code);
    if (!mounted) return;
    if (p == null) {
      // CATALOG-UX round 6: haptic rejection tick  eyes stay on the goods,
      // the phone says "no" (mirrors the red strip).
      unawaited(HapticFeedback.vibrate());
      setState(() => _strip = (text: context.str.scanUnknown, ok: false));
      return;
    }
    // The floor quantity lands directly  a scanned flour bag means "add a
    // pack", not "add one gram".
    // E4-PERLINE: the scan session rides the SAME global tier as the shelf —
    // the current cubit tier stamps the line CONCRETELY (B3).
    final wholesale = context.read<CatalogCubit>().state.wholesale;
    context.read<CartCubit>().addQty(
          p,
          p.minQty,
          tier: wholesale ? QuoteTier.wholesale : QuoteTier.retail,
        );
    // CATALOG-UX round 6: success tick  eyes-free confirmation that the
    // scan LANDED (the strip color is for the reader, the tick for the
    // worker holding the device one-handed).
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _strip = (
        text: context.str.scanAdded(
          context.str.productName(p.nameAr, p.nameEn),
          p.minQty,
        ),
        ok: true,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.scanTitle,
        mark: const ShopBrandMark(variant: ShopBrandMarkVariant.onDark),
        // Torch only exists with the real camera (no controller in tests /
        // error paths  the toggle would be a silent lie).
        actions: [
          // CATALOG-UX round 7: manual entry  NOT gated on the controller:
          // a dead camera must not lock the worker out of the session.
          IconButton(
            tooltip: str.scanManual,
            onPressed: _manualEntry,
            icon: const Icon(Icons.keyboard_rounded),
          ),
          if (_controller != null)
            IconButton(
              tooltip: str.scanTorch,
              onPressed: _toggleTorch,
              icon: Icon(
                _torchOn
                    ? Icons.flashlight_on_rounded
                    : Icons.flashlight_off_rounded,
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        // CATALOG-UX round 5: one-shot coach mark anchored to the bar —
        // the session contract (scan → cart, camera keeps rolling).
        child: AdawyCoachMark(
          markId: 'shop.scan',
          message: str.coachScan,
          store: widget.coachMarkStore,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.sm,
              AppSpacing.xl,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(str.scanDone),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => context.push('/home/quote'),
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    // CATALOG-UX round 5: the distinct-item count rides the
                    // CTA  the worker never counts in his head mid-session.
                    label: BlocBuilder<CartCubit, CartState>(
                      builder: (context, cart) {
                        final n = cart.lines.length;
                        return Text(
                          n > 0 ? str.scanOpenQuoteN(n) : str.scanOpenQuote,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // The session strip: the last scan's outcome, color-coded (the
          // camera view below stays live  scanning continues immediately).
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child: _strip == null
                ? const SizedBox.shrink()
                : ColoredBox(
                    color: _strip!.ok
                        ? scheme.primaryContainer
                        : scheme.errorContainer,
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.sm,
                            ),
                            child: Text(
                              _strip!.text,
                              style: tt.labelLarge?.copyWith(
                                color: _strip!.ok
                                    ? scheme.onPrimaryContainer
                                    : scheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          Expanded(
            child:
                widget.scannerBuilder?.call(_onCameraCode) ??
                MobileScanner(
                  controller: _realController,
                  onDetect: (capture) {
                    for (final b in capture.barcodes) {
                      final value = b.rawValue;
                      if (value != null && value.trim().isNotEmpty) {
                        _onCameraCode(value.trim());
                        return;
                      }
                    }
                  },
                  // Camera-less devices / denied permission degrade to an
                  // honest message  never a black void.
                  errorBuilder: (context, error) => Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.no_photography_rounded,
                          size: 56,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          str.scanUnavailable,
                          style: tt.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                 ),
           ),
         ],
       ),
     );
   }
 }

/// The manual-entry dialog (P-1): owns its TextEditingController — created
/// with the State, disposed with it (after the pop transition fully
/// unmounts the field). Pops the raw text; the opener keeps the trim/
/// empty-guard/_onCode logic. Visual tree identical to the old inline
/// AlertDialog.
class _ManualEntryDialog extends StatefulWidget {
  const _ManualEntryDialog();

  @override
  State<_ManualEntryDialog> createState() => _ManualEntryDialogState();
}

class _ManualEntryDialogState extends State<_ManualEntryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return AlertDialog(
      title: Text(str.scanManual),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(hintText: str.scanManualHint),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(str.scanManualAdd),
        ),
      ],
    );
  }
}
