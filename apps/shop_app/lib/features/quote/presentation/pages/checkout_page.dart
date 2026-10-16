import 'dart:async';

import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/rating/data/rating_prefs.dart';
import 'package:shop_app/features/rating/presentation/rating_prompt_card.dart';
import 'package:shop_app/features/rating/review_prompter.dart';
import 'package:shop_app/features/quote/services/quote_service.dart';
import 'package:shop_app/shared/utils/bidi_isolate.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'package:shop_app/shared/data/egypt_governorates.dart';
import 'package:shop_app/shared/data/pricing_strategies.dart';
import 'package:shop_app/shared/theme/shop_identity_theme.dart';
import 'package:shop_app/shared/theme/shop_identity_type.dart';
import 'package:shop_app/shared/theme/shop_identity_tokens.dart';
import 'package:shop_app/shared/widgets/shop_brand_mark.dart';
import 'package:shop_app/shared/widgets/shop_price_text.dart';

part 'checkout_sections.dart';
part 'checkout_form.dart';

/// SHOP-F1 CHECKOUT  the identity-native order page (handoff README §8
/// row 12). Reachability is the FLAG GATE and lives at the CALLER (the
/// quote-page CTA + route launch fire only when SHOP_IDENTITY is ON) —
/// inside the page there is nothing to flag-gate: no flag-off design
/// exists for checkout, so the page reads no flag.
///
/// Anatomy: single column  name (2–80), Egyptian mobile (W2), governorate
/// (27 Egypt pairs), address, optional email + business, notes (≤ 2000),
/// then the summary (lines count + TOTAL via formatMoney  LATIN digits,
/// read-only cart state), the payment radio pair, and a full-width 44 px
/// [Place order] (disabled until valid). Labels 14/500 above fields, 20 px
/// rows, `*` in red.
///
/// THE HANDOFF IS THE EXISTING SUBMIT  verbatim: the same
/// `cart.submitQuote(...)` call the quote page makes, with its `_send`
/// choreography mirrored (stable id, outbox snapshot, clear, haptics, sync
/// trigger, queued/sent snackbar + receipt action, typed Quote*Exception
/// handling). Governorate + address compose the ONE delivery-address
/// payload home through the SAME `setDelivery` mirror the footer uses;
/// §8 fields with no payload home (email, business, notes, payment) stay
/// page-local  a payload extension is a separate contract task
/// (three-mirror rule), never smuggled in here.
///
/// SHOP-TRIM-2 precedent: the §8 anatomy pieces live in the
/// `checkout_sections.dart` part of THIS library (500L cap, AGENTS §4.8) —
/// same privates, no public surface.
class CheckoutPage extends StatefulWidget {
  /// B4b-3 seam (house ScanPage/QuotePage precedent): production resolves
  /// via GetIt; tests inject fakes.
  final OutboxService? outboxService;

  /// TIPS-2 seam (same house precedent): the native-review prompter  the
  /// real impl is plugin-backed and lives ONLY behind this seam; tests
  /// never construct it.
  final ReviewPrompter? reviewPrompter;

  /// UNFREEZE-1 seam (tier-select uncoupling): null (production) reads the
  /// live [CatalogCubit] switch exactly as before; a test passes an explicit
  /// tier to prove pricing without toggling the global cubit.
  final bool? wholesaleOverride;

  const CheckoutPage({
    super.key,
    this.outboxService,
    this.reviewPrompter,
    this.wholesaleOverride,
  });

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}
