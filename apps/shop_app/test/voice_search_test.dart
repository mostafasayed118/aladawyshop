import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/adawy_l10n.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/data/database/app_database.dart';
import 'package:shop_app/data/repositories/repositories.dart';
import 'package:shop_app/data/database/seed.dart';
import 'package:shop_app/injection.dart';
import 'package:shop_app/features/quote/presentation/cubit/cart_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:shop_app/features/catalog/presentation/cubit/voice_search_cubit.dart';
import 'package:shop_app/features/catalog/presentation/pages/catalog_page.dart';
import 'package:shop_app/features/catalog/services/voice_search_recognizer.dart';
import 'package:shop_app/features/sync/services/connectivity.dart';
import 'package:shop_app/features/sync/presentation/cubit/sync_cubit.dart';
import 'fakes.dart';
import 'notifications_test_support.dart';

/// TASK T3: voice search — the mic entry fills the EXISTING search field and
/// rides the same debounced typed-search path; denial explains + offers the
/// OS settings hop; errors keep whatever the user already typed.
void main() {
  late AppDatabase db;
  late CompanyConfig supplies;

  setUp(() async {
    await sl.reset();
    db = AppDatabase(NativeDatabase.memory());
    supplies = CompanyConfig('supplies');
    await seedSupplies(db, supplies);
    sl.registerSingleton<AppDatabase>(db);
    sl.registerSingleton<ProductRepository>(
      ProductRepository(db: db, company: supplies),
    );
    sl.registerSingleton(ManualConnectivity());
  });

  tearDown(() async {
    await sl.reset();
    await db.close();
  });

  SyncCubit makeSync() {
    final outbox = OutboxService(db: db, company: supplies);
    return SyncCubit(
      push: SyncEngine(outbox: outbox, transport: FakePushTransport()),
      pull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesPull: PullEngine(outbox: outbox, transport: FakePullTransport()),
      quotesApply: (_) async {},
      outbox: outbox,
      connectivity: sl<ManualConnectivity>(),
      productsApply: (_) async {},
    );
  }

  Widget harness(CatalogCubit cubit, _FakeRecognizer mic) => MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: MultiBlocProvider(
      providers: [
        BlocProvider.value(value: CartCubit()),
        BlocProvider.value(value: cubit),
        BlocProvider.value(value: makeSync()),
        // NOTIF N-UI harness patch: the catalog bell's provider.
        BlocProvider.value(value: silentCubitWithOwnDb()),
      ],
      child: ShopCatalogPage(voiceRecognizer: () => mic),
    ),
  );

  testWidgets(
    'T3: spoken words fill the search field and drive the same debounced search; AR locale preferred; mic toggle stops',
    (t) async {
      final mic = _FakeRecognizer();
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(harness(cubit, mic));
      await t.pumpAndSettle();

      // Idle strip is invisible — layout identical to the pre-voice page.
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      expect(
        find.text(const AppStrings('ar').voiceSearchListening),
        findsNothing,
      );

      await t.tap(find.byIcon(Icons.mic_none_rounded));
      await t.pump();
      await t.pump();
      // Listening: tinted mic + live strip; the session picked the AR locale.
      expect(
        find.text(const AppStrings('ar').voiceSearchListening),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
      expect(mic.listenLocaleId, 'ar_EG');

      // Partial result — the FIELD fills immediately, the cubit query waits
      // for the 250ms debounce (same path as typing).
      mic.onResult!(const VoiceUtterance('شاليموه', false));
      await t.pump();
      expect(find.text('شاليموه'), findsOneWidget);
      expect(cubit.state.query, isEmpty);

      mic.onResult!(const VoiceUtterance('شاليموه', true));
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      expect(cubit.state.query, 'شاليموه');
      expect(find.text('شاليموه سوستة'), findsOneWidget);
      expect(find.text('كيس زيبر مكسرات'), findsNothing);

      // Second mic tap ends the session (stop() lets the platform deliver
      // the final result); the strip shrinks away again.
      await t.tap(find.byIcon(Icons.mic_rounded));
      await t.pump();
      await t.pump();
      expect(mic.stopped, isTrue);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets(
    'T3: denied → rationale + open-settings affordance; field and query untouched',
    (t) async {
      final mic = _FakeRecognizer(initResult: false);
      final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
      await t.pumpWidget(harness(cubit, mic));
      await t.pumpAndSettle();

      await t.tap(find.byIcon(Icons.mic_none_rounded));
      await t.pump();
      await t.pump();
      expect(
        find.text(const AppStrings('ar').voiceSearchDenied),
        findsOneWidget,
      );
      expect(
        find.text(const AppStrings('ar').voiceSearchOpenSettings),
        findsOneWidget,
      );
      // Nothing leaked into the search path.
      expect(cubit.state.query, isEmpty);
      expect(find.text('كيس زيبر مكسرات'), findsOneWidget);

      // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('T3: recognition error keeps the typed text and the live query', (
    t,
  ) async {
    final mic = _FakeRecognizer();
    final cubit = CatalogCubit(repo: sl<ProductRepository>())..load();
    await t.pumpWidget(harness(cubit, mic));
    await t.pumpAndSettle();

    // A typed query first — this is the text an error must NOT destroy.
    await t.enterText(find.byType(TextField), 'زيبر');
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(cubit.state.query, 'زيبر');

    await t.tap(find.byIcon(Icons.mic_none_rounded));
    await t.pump();
    await t.pump();
    mic.onError!(const VoiceRecognitionError('error_network'));
    await t.pump();
    expect(find.text(const AppStrings('ar').voiceSearchError), findsOneWidget);
    expect(cubit.state.query, 'زيبر');
    expect(find.text('كيس زيبر مكسرات'), findsOneWidget);

    // Unmount providers (closes SyncCubit) + flush drift's fake-zone timer.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(milliseconds: 200));
  });

  test(
    'T3 locale ladder: EN fallback, then device default, then locales() throw',
    () async {
      Future<String?> listenLocaleFor(List<String> ids) async {
        final mic = _FakeRecognizer(localeIds: ids);
        final c = VoiceSearchCubit(recognizer: () => mic);
        await c.toggle();
        await c.close();
        return mic.listenLocaleId;
      }

      expect(await listenLocaleFor(const ['en_US', 'fr_FR']), 'en_US');
      expect(await listenLocaleFor(const ['fr_FR', 'de_DE']), isNull);
      expect(await listenLocaleFor(const []), isNull);
    },
  );

  test(
    'T3: permission-shaped error → denied (settings hop), not generic error',
    () async {
      final mic = _FakeRecognizer();
      final c = VoiceSearchCubit(recognizer: () => mic);
      await c.toggle();
      mic.onError!(const VoiceRecognitionError('error_no_permission'));
      expect(c.state.status, VoiceSearchStatus.denied);
      await c.close();
      expect(mic.stopped, isTrue);
    },
  );
}

/// Minimal in-memory recognizer fake — the ONLY thing a widget test needs;
/// plugin types never cross the seam.
class _FakeRecognizer implements VoiceSearchRecognizer {
  _FakeRecognizer({
    this.initResult = true,
    this.localeIds = const ['ar_EG', 'en_US'],
  });

  bool initResult;
  List<String> localeIds;

  void Function(VoiceUtterance utterance)? onResult;
  void Function(VoiceRecognitionError error)? onError;
  void Function(String status)? onStatus;
  String? listenLocaleId;
  bool stopped = false;

  @override
  Future<bool> initialize({
    required void Function(VoiceRecognitionError error) onError,
    required void Function(String status) onStatus,
  }) async {
    this.onError = onError;
    this.onStatus = onStatus;
    return initResult;
  }

  @override
  Future<List<String>> locales() async => localeIds;

  @override
  Future<void> listen({
    required void Function(VoiceUtterance utterance) onResult,
    String? localeId,
  }) async {
    this.onResult = onResult;
    listenLocaleId = localeId;
  }

  @override
  Future<void> stop() async {
    stopped = true;
  }

  @override
  bool get isListening => false;
}
