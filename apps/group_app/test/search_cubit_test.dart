import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/features/search/presentation/cubit/search_cubit.dart';
import 'package:group_app/injection.dart';
import 'test_supabase_config.dart';

/// G3 search bloc gates over the REAL bundled content (no fakes — the
/// content layer is the contract): hit counts, name matching in both
/// languages, and the company filter chips.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initDI(supabaseOverride: testSupabase);
  });

  SearchCubit build() => SearchCubit(sl(), sl());

  test('load: 68 hits (15 pack + 53 shop), company names resolved', () async {
    final cubit = build();
    await cubit.load();
    final state = cubit.state;
    expect(state.status, SearchStatus.ready);
    expect(state.results.length, 68);
    expect(state.companyNames['pack']?.en, 'Adawy Pack');
    expect(state.companyNames['supplies']?.en, 'Adawy Supplies');
    expect(state.companyNames['pack']?.ar, isNotEmpty);
  });

  test('query matches EN names (case-insensitive)', () async {
    final cubit = build();
    await cubit.load();
    cubit.setQuery('tea');
    expect(cubit.state.results, isNotEmpty);
    expect(cubit.state.results.map((h) => h.slug), contains('59'));
  });

  test('query matches AR names', () async {
    final cubit = build();
    await cubit.load();
    cubit.setQuery('شاي');
    expect(cubit.state.results.map((h) => h.slug), contains('59'));
  });

  test('query matches pack slugs/names across catalogs', () async {
    final cubit = build();
    await cubit.load();
    cubit.setQuery('pouch');
    final slugs = cubit.state.results.map((h) => h.slug).toSet();
    expect(slugs, contains('stand-up-pouch'));
    expect(slugs, contains('stand-up-pouch-with-zipper'));
  });

  test('no results for garbage query', () async {
    final cubit = build();
    await cubit.load();
    cubit.setQuery('zzzznope');
    expect(cubit.state.results, isEmpty);
  });

  test('company filter: pack 15, supplies 53, combined with query', () async {
    final cubit = build();
    await cubit.load();
    cubit.setCompany(CatalogCompanyFilter.pack);
    expect(cubit.state.results.length, 15);
    expect(cubit.state.results.every((h) => h.companyId == 'pack'), true);

    cubit.setCompany(CatalogCompanyFilter.supplies);
    expect(cubit.state.results.length, 53);

    // 'tea' matches both paper tea cups (7oz + 9oz), both shop items.
    cubit.setQuery('tea');
    expect(cubit.state.results.length, 2);
    expect(cubit.state.results.map((h) => h.slug).toSet(), {'59', '224'});

    cubit.setCompany(CatalogCompanyFilter.all);
    cubit.setQuery('');
    expect(cubit.state.results.length, 68);
  });
}
