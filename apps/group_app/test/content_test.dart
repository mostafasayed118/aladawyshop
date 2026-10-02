import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/shared/content/group_content_models.dart';
import 'package:group_app/shared/content/group_content_repository.dart';

/// G1 content gates: the bundled JSON parses into typed models, both
/// locales are complete, the timeline/stats/site numbers match the pinned
/// expectations (adawygroup.com = source of truth, NOT the Profile PDF),
/// and every asset path referenced by the JSON exists on disk.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final repo = GroupContentRepository();
  late GroupContent content;

  setUpAll(() async {
    content = await repo.load();
  });

  test('loader parses both locales (pinned site strings)', () async {
    expect(
      content.about.mission.byLocale('en'),
      'Build connected systems around real business needs, helping '
      'ambitious businesses grow with greater clarity, structure and '
      'scalability.',
    );
    expect(
      content.about.mission.byLocale('ar'),
      'بناء أنظمة مترابطة حول احتياجات البزنس الحقيقية، لمساعدة الشركات '
      'الطموحة على النمو بوضوح وهيكل وقدرة أكبر على التوسع.',
    );
    final studio = content.companies.singleWhere((c) => c.id == 'studio');
    expect(
      studio.tagline.byLocale('en'),
      'Brand strategy and design that gives each business a clear '
      'position, identity and system for growth.',
    );
    final pack = content.companies.singleWhere((c) => c.id == 'pack');
    expect(pack.sector.byLocale('ar'), 'تصنيع التغليف');
    // Second load serves the parse-once cache.
    final again = await repo.load();
    expect(identical(content, again), isTrue);
  });

  test(
    'every company has complete AR+EN name/sector/tagline/about/offerings',
    () {
      expect(content.companies.map((c) => c.id), [
        'group',
        'studio',
        'pack',
        'print',
        'supplies',
        'marketing',
        'business-development',
      ]);
      for (final c in content.companies) {
        void complete(BiText t, String field) {
          expect(t.ar.trim(), isNotEmpty, reason: '${c.id}.$field.ar');
          expect(t.en.trim(), isNotEmpty, reason: '${c.id}.$field.en');
        }

        complete(c.name, 'name');
        complete(c.sector, 'sector');
        complete(c.tagline, 'tagline');
        complete(c.about, 'about');
        complete(c.offeringsTitle, 'offeringsTitle');
        expect(c.offerings, isNotEmpty, reason: '${c.id}.offerings');
        for (final o in c.offerings) {
          expect(o.ar.trim(), isNotEmpty, reason: '${c.id} offering ar');
          expect(o.en.trim(), isNotEmpty, reason: '${c.id} offering en');
        }
        expect(c.url, startsWith('https://adawygroup.com'));
      }
    },
  );

  test('timeline is ascending, starts at 1971, present sorts last', () {
    final years = content.timeline.map((m) => m.year).toList();
    expect(years.first, '1971');
    expect(years.last, 'present');
    final numeric = years.take(years.length - 1).map(int.parse).toList();
    for (var i = 1; i < numeric.length; i++) {
      expect(
        numeric[i],
        greaterThan(numeric[i - 1]),
        reason: 'timeline not ascending at ${years[i]}',
      );
    }
    expect(years, hasLength(6));
    for (final m in content.timeline) {
      expect(m.title.ar.trim(), isNotEmpty, reason: '${m.year} title ar');
      expect(m.title.en.trim(), isNotEmpty, reason: '${m.year} title en');
      expect(m.body.ar.trim(), isNotEmpty, reason: '${m.year} body ar');
      expect(m.body.en.trim(), isNotEmpty, reason: '${m.year} body en');
    }
  });

  test('stats match the pinned site table (Profile PDF numbers excluded)', () {
    final stats = {for (final s in content.stats) s.id: s};
    const pinned = {
      'founded': (1971, false),
      'years': (56, true),
      'companies': (10, false),
      'businesses': (35, true),
      'clients': (1600, true),
    };
    expect(stats.keys.toSet(), pinned.keys.toSet());
    pinned.forEach((id, expected) {
      expect(stats[id]!.value, expected.$1, reason: id);
      expect(stats[id]!.plus, expected.$2, reason: id);
    });
    // The Profile PDF carries 65+ years / 100+ clients — must never leak in.
    final values = stats.values.map((s) => s.value).toSet();
    expect(values.contains(65), isFalse, reason: 'Profile-PDF years leaked');
    expect(values.contains(100), isFalse, reason: 'Profile-PDF clients leaked');
  });

  test('about structure matches the site sections', () {
    expect(content.about.values, hasLength(5));
    expect(content.about.pillars, hasLength(4));
    expect(content.about.executionFlow, hasLength(3));
    expect(content.about.journey, hasLength(6));
    expect(content.about.industries, hasLength(8));
    expect(content.about.founder.name.byLocale('en'), 'Ahmed Aladawy');
    expect(
      content.about.founder.quote.en,
      contains('becoming more'),
    ); // the site's founder quote
  });

  test('contact + locations parse with Egypt-bounded coordinates', () {
    expect(content.contact.phone, '+20 100 000 2091');
    expect(content.contact.email, 'info@adawygroup.com');
    expect(content.locations, hasLength(3));
    final kinds = content.locations.map((l) => l.kind).toSet();
    expect(kinds, {'hq', 'plant'});
    for (final l in content.locations) {
      expect(l.lat, inInclusiveRange(27, 32), reason: l.id);
      expect(l.lng, inInclusiveRange(30, 35), reason: l.id);
      expect(l.address.ar.trim(), isNotEmpty, reason: l.id);
      expect(l.address.en.trim(), isNotEmpty, reason: l.id);
      expect(l.source, isNotEmpty, reason: l.id);
    }
  });

  test('every JSON asset reference exists on disk', () async {
    final raw = await rootBundle.loadString(
      'assets/content/group_content.json',
    );
    final refs = <String>{};
    void walk(Object? node) {
      if (node is Map<String, Object?>) {
        node.values.forEach(walk);
      } else if (node is List<Object?>) {
        node.forEach(walk);
      } else if (node is String && node.startsWith('assets/')) {
        refs.add(node);
      }
    }

    walk(jsonDecode(raw));
    expect(
      refs,
      isNotEmpty,
      reason: 'the walk must actually collect references',
    );
    for (final ref in refs) {
      final f = File(ref);
      expect(f.existsSync(), isTrue, reason: 'missing bundled asset $ref');
      expect(f.lengthSync(), greaterThan(0), reason: ref);
    }
  });
}
