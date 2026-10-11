import 'package:adawy_auth/adawy_auth.dart';
import 'package:adawy_core/adawy_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

/// E10 DEVICE PROOF: pattern-lock vs ListView gesture-arena contention.
///
/// Claim E10: the vertical pan on PatternLock (adawy_auth
/// pattern_lock.dart onPanStart/onPanUpdate) vs the enclosing ListView
/// scroll (pattern_pages.dart:36-63 PatternSetupPage, 94-107
/// PatternLockPage) can swallow pattern segments on small screens.
///
/// This file mounts the REAL PatternSetupPage (not a stub pattern
/// implementation) on the real device (Infinix X6882, Android 14,
/// id 13372704AR007777) via
/// `flutter test integration_test/pattern_scroll_contention_test.dart
/// -d 13372704AR007777` (from apps/shop_app) and proves:
///  1. a slow drag across the dots lights EVERY expected dot AND the
///     enclosing ListView scroll offset does not change (pattern wins);
///  2. a fling from an empty area scrolls the list AND registers no
///     pattern input.
///
/// Placement note: the brief suggested packages/adawy_auth/
/// integration_test/, but a package has no android/ runner so
/// `flutter test -d` fails with "No application found for
/// TargetPlatform.android_arm64" (proven this session). The test therefore
/// lives in apps/shop_app/integration_test/ (shop_app depends on
/// adawy_auth and ships the Android runner) while still exercising the
/// REAL adawy_auth page widget. Harness-only delta: integration_test SDK
/// dep in shop_app dev_dependencies (zero app-code usage).
///
/// Harness notes (fidelity + bounds):
/// - REAL page widget: PatternSetupPage with a real AuthCubit backed by
///   in-memory secure storage (no platform channels). Default bio seam is
///   untouched by this page (no channel calls on pump). No stub
///   GestureDetector copy of the pattern logic.
/// - The production page fits tall phone screens (~850px logical) without
///   scrolling, which would make the scroll assertions VACUOUS. The harness
///   constrains the page to 480px tall (SizedBox) so the SAME ListView +
///   PatternLock nesting (pattern_pages.dart:36-63) becomes scrollable
///   (maxScrollExtent > 0 is asserted). Gesture-arena semantics are
///   unaffected by the outer height.
/// - Vertical-first path [0, 3, 6, 7, 8]: down the left column (the
///   scroll-competing direction) then across the bottom row. Five dots
///   also satisfy AuthCubit.savePattern's >= 4 guard, so success emits
///   biometricRequired (asserted) instead of the too-short error path.
/// - Bounded waits only: 30ms pump steps during the drag, 100ms poll loop
///   (max 20 iterations = 2s) for fling settle. No blind long sleeps, no
///   pumpAndSettle near tickers.
class _MemoryStorage extends FlutterSecureStorage {
  final map = <String, String>{};
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map[key];
  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }

  @override
  Future<void> deleteAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => map.clear();
}

const _testConfig = AuthConfig(
  demoEmail: 'test@adawy.test',
  demoPassword: 'Test#1234',
  demoOtp: '654321',
);

AuthCubit _makeCubit(_MemoryStorage mem) {
  final store = SecureStorageService(mem);
  return AuthCubit(AuthRepository(store, _testConfig), store);
}

// AdawyAppBar reads GoRouter (context.canPop) at build, so the REAL page
// must pump inside a REAL GoRouter (house pattern from
// passkey_login_page_test REVIEW-FIX F1). The Center + 480px SizedBox forces
// the production ListView into a scrollable viewport (see header): a route
// page imposes TIGHT full-screen constraints that ignore a bare SizedBox,
// while Center passes LOOSE constraints so the 480px height holds and the
// inner Scaffold sizes to it.
Future<void> _pumpProofPage(WidgetTester t, AuthCubit cubit) async {
  final router = GoRouter(
    initialLocation: '/proof',
    routes: [
      GoRoute(
        path: '/proof',
        builder: (_, _) => Center(
          child: BlocProvider.value(
            value: cubit,
            child: SizedBox(
              height: 480,
              child: PatternSetupPage(onBiometricRequired: () {}),
            ),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(MaterialApp.router(routerConfig: router));
}

Finder _boardPaint() => find.descendant(
  of: find.byType(PatternLock),
  matching: find.byType(CustomPaint),
);

Offset _dotCenter(WidgetTester t, Finder board, int idx) {
  final topLeft = t.getTopLeft(board);
  final size = t.getSize(board);
  final cell = size.width / 3;
  return topLeft +
      Offset((idx % 3) * cell + cell / 2, (idx ~/ 3) * cell + cell / 2);
}

List<int> _painterPath(WidgetTester t, Finder board) {
  final dynamic painter = t.widget<CustomPaint>(board).painter;
  final List<dynamic> raw = painter.path as List<dynamic>;
  return raw.map((e) => e as int).toList();
}

ScrollableState _pageScrollable(WidgetTester t) {
  final finder = find.descendant(
    of: find.byType(PatternSetupPage),
    matching: find.byType(Scrollable),
  );
  return t.state<ScrollableState>(finder.first);
}

List<Offset> _lerpPath(List<Offset> dots, int stepsPerSegment) {
  final out = <Offset>[];
  for (var s = 0; s < dots.length - 1; s++) {
    final a = dots[s];
    final b = dots[s + 1];
    for (var i = 1; i <= stepsPerSegment; i++) {
      final f = i / stepsPerSegment;
      out.add(Offset(a.dx + (b.dx - a.dx) * f, a.dy + (b.dy - a.dy) * f));
    }
  }
  return out;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'E10-1: slow vertical drag lights every dot, list does not scroll',
    (t) async {
      final mem = _MemoryStorage();
      final cubit = _makeCubit(mem);
      addTearDown(cubit.close);

      await _pumpProofPage(t, cubit);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));

      final board = _boardPaint();
      expect(board, findsOneWidget);

      final scroll = _pageScrollable(t);
      expect(
        scroll.position.maxScrollExtent,
        greaterThan(0),
        reason: 'harness must be scrollable or the no-scroll assert is vacuous',
      );
      final before = scroll.position.pixels;

      const expected = [0, 3, 6, 7, 8];
      final dots = [for (final i in expected) _dotCenter(t, board, i)];

      final gesture = await t.startGesture(dots.first);
      await t.pump(const Duration(milliseconds: 30));
      for (final p in _lerpPath(dots, 6)) {
        await gesture.moveTo(p);
        await t.pump(const Duration(milliseconds: 30));
      }

      // Pattern won the arena: every expected dot lit BEFORE lift.
      expect(
        _painterPath(t, board),
        expected,
        reason: 'slow drag must light every expected dot',
      );
      // Enclosing ListView did not move during the pattern stroke.
      expect(
        _pageScrollable(t).position.pixels,
        moreOrLessEquals(before, epsilon: 0.5),
        reason: 'ListView scroll offset must not change during pattern drag',
      );

      await gesture.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));

      // Five-dot path passes the >= 4 guard: gate advances on device.
      expect(cubit.state.status, AuthStatus.biometricRequired);
    },
  );

  testWidgets('E10-2: fling from empty area scrolls, no pattern input', (
    t,
  ) async {
    final mem = _MemoryStorage();
    final cubit = _makeCubit(mem);
    addTearDown(cubit.close);

    await _pumpProofPage(t, cubit);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final board = _boardPaint();
    expect(board, findsOneWidget);

    final scroll = _pageScrollable(t);
    expect(
      scroll.position.maxScrollExtent,
      greaterThan(0),
      reason: 'harness must be scrollable or the scroll assert is vacuous',
    );
    final before = scroll.position.pixels;

    // Empty area: the header icon lives in the GlassCard, ~200px above the
    // pattern board and inside the same ListView but outside PatternLock.
    final emptyArea = find.byIcon(Icons.grid_3x3_rounded);
    expect(emptyArea, findsOneWidget);
    await t.fling(emptyArea, const Offset(0, -300), 800);
    await t.pump();

    // Bounded settle poll: max 20 x 100ms = 2s.
    var settled = _pageScrollable(t).position.pixels;
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
      final cur = _pageScrollable(t).position.pixels;
      if ((cur - settled).abs() < 0.5) {
        settled = cur;
        break;
      }
      settled = cur;
    }

    // The list scrolled away from its start.
    expect(
      settled,
      greaterThan(before + 5),
      reason: 'fling from empty area must scroll the ListView',
    );
    // No pattern input was registered by the scroll fling.
    expect(
      _painterPath(t, board),
      isEmpty,
      reason: 'scroll fling must not light pattern dots',
    );
    expect(cubit.state.status, AuthStatus.initial);
    expect(await SecureStorageService(mem).hasPattern(), isFalse);
  });
}
