import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:shop_app/shared/data/catalog_category_store.dart';
import 'package:shop_app/shared/data/catalog_sort_store.dart';
import 'package:shop_app/shared/data/catalog_tier_store.dart';
import 'package:shop_app/shared/data/recent_searches_store.dart';

/// SHOP-PREFS: the `adawy_catalog.*` keys are a cross-release contract —
/// prefs written by a previous app release must still be read after an
/// update. This test pins every key string VERBATIM plus the native
/// SharedPreferences type it persists under (a type change silently
/// orphans the old value), and pins the recent-searches cap/dedup
/// behavior that survives the consolidation onto core's PrefsStore.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('shop prefs identity contract', () {
    test('catalog sort: key + int type + legacy value survives', () async {
      SharedPreferences.setMockInitialValues({'adawy_catalog.sort': 2});
      final store = const SharedPrefsCatalogSortStore();
      expect(await store.read(), 2);

      SharedPreferences.setMockInitialValues({});
      await store.write(1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get('adawy_catalog.sort'), isA<int>());
      expect(prefs.getInt('adawy_catalog.sort'), 1);
    });

    test('catalog tier: key + bool type + legacy value survives', () async {
      SharedPreferences.setMockInitialValues({'adawy_catalog.wholesale': true});
      final store = const SharedPrefsCatalogTierStore();
      expect(await store.read(), isTrue);

      SharedPreferences.setMockInitialValues({});
      await store.write(false);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get('adawy_catalog.wholesale'), isA<bool>());
      expect(prefs.getBool('adawy_catalog.wholesale'), isFalse);
    });

    test(
      'catalog category: key + string type + legacy value survives',
      () async {
        SharedPreferences.setMockInitialValues({
          'adawy_catalog.category': 'أكياس',
        });
        final store = const SharedPrefsCatalogCategoryStore();
        expect(await store.read(), 'أكياس');

        SharedPreferences.setMockInitialValues({});
        await store.write('');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.get('adawy_catalog.category'), isA<String>());
        expect(prefs.getString('adawy_catalog.category'), '');
      },
    );

    test(
      'recent searches: key + stringList type + legacy value survives',
      () async {
        SharedPreferences.setMockInitialValues({
          'adawy_catalog.recent_searches': <String>['قفازات', 'أكياس'],
        });
        final store = const SharedPrefsRecentSearchesStore();
        expect(await store.read(), ['قفازات', 'أكياس']);

        SharedPreferences.setMockInitialValues({});
        await store.record('شرائط');
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.get('adawy_catalog.recent_searches');
        expect(raw, isA<List<String>>());
        expect(prefs.getStringList('adawy_catalog.recent_searches'), ['شرائط']);
      },
    );

    test('recent searches: dedup moves hit to front', () async {
      SharedPreferences.setMockInitialValues({
        'adawy_catalog.recent_searches': <String>['أ', 'ب', 'ج'],
      });
      final store = const SharedPrefsRecentSearchesStore();
      await store.record('ب');
      expect(await store.read(), ['ب', 'أ', 'ج']);
    });

    test('recent searches: capped at 5', () async {
      SharedPreferences.setMockInitialValues({
        'adawy_catalog.recent_searches': <String>['1', '2', '3', '4'],
      });
      final store = const SharedPrefsRecentSearchesStore();
      await store.record('5');
      await store.record('6');
      expect(await store.read(), ['6', '5', '1', '2', '3']);
    });

    test('recent searches: blank query is a no-op', () async {
      SharedPreferences.setMockInitialValues({
        'adawy_catalog.recent_searches': <String>['أ'],
      });
      final store = const SharedPrefsRecentSearchesStore();
      await store.record('   ');
      expect(await store.read(), ['أ']);
    });
  });
}
