import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shop_app/shared/locale/locale_cubit.dart';

/// CATALOG-UX round 4: the AR/EN switcher — toggle flips MaterialApp's
/// locale (context.str follows Localizations), the choice persists via the
/// store, and the boot seed restores it (fail-closed to Arabic).
void main() {
  String activeLanguage(WidgetTester t) => Localizations.localeOf(
    t.element(find.byType(Scaffold).first),
  ).languageCode;

  testWidgets('toggle flips the active MaterialApp locale + persists', (
    t,
  ) async {
    final store = _FakeLocaleStore();
    final cubit = LocaleCubit(store: store);
    expect(store.written, isNull);

    await t.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: BlocBuilder<LocaleCubit, Locale>(
          bloc: cubit,
          builder: (context, locale) => MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => context.read<LocaleCubit>().toggle(),
                    child: const Text('TOGGLE'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(activeLanguage(t), 'ar'); // Arabic default

    await t.tap(find.text('TOGGLE'));
    await t.pumpAndSettle();
    expect(activeLanguage(t), 'en');
    expect(store.written, 'en');

    await t.tap(find.text('TOGGLE'));
    await t.pumpAndSettle();
    expect(activeLanguage(t), 'ar');
    expect(store.written, 'ar');
  });

  test(
    'boot seed restores the persisted EN; garbage values fail closed',
    () async {
      final en = LocaleCubit(store: _FakeLocaleStore('en'))..seed();
      await Future<void>.delayed(Duration.zero);
      expect(en.state.languageCode, 'en');

      final garbage = LocaleCubit(store: _FakeLocaleStore('fr'))..seed();
      await Future<void>.delayed(Duration.zero);
      expect(garbage.state.languageCode, 'ar');

      final none = LocaleCubit(store: _FakeLocaleStore(null))..seed();
      await Future<void>.delayed(Duration.zero);
      expect(none.state.languageCode, 'ar');
    },
  );
}

class _FakeLocaleStore implements LocaleStore {
  _FakeLocaleStore([this.savedRead]);
  final String? savedRead;
  String? written;

  @override
  Future<String?> read() async => savedRead;

  @override
  Future<void> write(String languageCode) async => written = languageCode;
}
