import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'group_content_models.dart';

/// Loads the bundled portfolio content (assets/content/group_content.json),
/// parses it ONCE, and hands out typed [GroupContent]. No network, no Drift
/// — fully offline by design. Parsing is strict: a missing/mistyped key
/// throws immediately with the offending JSON path (fail loud at dev time,
/// never silently render half content).
class GroupContentRepository {
  static const _assetPath = 'assets/content/group_content.json';

  GroupContent? _cache;

  Future<GroupContent> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(_assetPath);
    return _cache = _parse((jsonDecode(raw) as Map<String, Object?>));
  }

  // ── strict shape helpers ──────────────────────────────────────────────
  Never _fail(String path, String problem) =>
      throw FormatException('group_content.json at "$path": $problem');

  Map<String, Object?> _map(Object? value, String path) {
    if (value is Map<String, Object?>) return value;
    return _fail(path, 'expected an object');
  }

  List<Object?> _list(Object? value, String path) {
    if (value is List<Object?>) return value;
    return _fail(path, 'expected a list');
  }

  String _str(Object? value, String path) {
    if (value is String && value.isNotEmpty) return value;
    return _fail(path, 'expected a non-empty string');
  }

  int _int(Object? value, String path) {
    if (value is int) return value;
    return _fail(path, 'expected an int');
  }

  double _double(Object? value, String path) {
    if (value is num) return value.toDouble();
    return _fail(path, 'expected a number');
  }

  BiText _bi(Object? value, String path) {
    final m = _map(value, path);
    return BiText(
      ar: _str(m['ar'], '$path.ar'),
      en: _str(m['en'], '$path.en'),
    );
  }

  // ── parsers ───────────────────────────────────────────────────────────
  GroupContent _parse(Map<String, Object?> json) {
    final meta = _map(json['meta'], 'meta');
    final about = _map(json['about'], 'about');
    final contact = _map(json['contact'], 'contact');

    final rawStats = _list(json['stats'], 'stats');
    final stats = [
      for (var i = 0; i < rawStats.length; i++)
        _stat(_map(rawStats[i], 'stats[$i]'), 'stats[$i]'),
    ];

    final rawValues = _list(about['values'], 'about.values');
    final values = [
      for (var i = 0; i < rawValues.length; i++)
        _value(_map(rawValues[i], 'about.values[$i]'), 'about.values[$i]'),
    ];

    final rawPillars = _list(about['pillars'], 'about.pillars');
    final pillars = [
      for (var i = 0; i < rawPillars.length; i++)
        _pillar(_map(rawPillars[i], 'about.pillars[$i]'), 'about.pillars[$i]'),
    ];

    final rawFlow = _list(about['executionFlow'], 'about.executionFlow');
    final executionFlow = [
      for (var i = 0; i < rawFlow.length; i++)
        _flowStep(_map(rawFlow[i], 'about.executionFlow[$i]'),
            'about.executionFlow[$i]'),
    ];

    final rawJourney = _list(about['journey'], 'about.journey');
    final journey = [
      for (var i = 0; i < rawJourney.length; i++)
        _journeyStage(
            _map(rawJourney[i], 'about.journey[$i]'), 'about.journey[$i]'),
    ];

    final rawIndustries = _list(about['industries'], 'about.industries');
    final industries = [
      for (var i = 0; i < rawIndustries.length; i++)
        _bi(rawIndustries[i], 'about.industries[$i]'),
    ];

    final rawTimeline = _list(json['timeline'], 'timeline');
    final timeline = [
      for (var i = 0; i < rawTimeline.length; i++)
        _milestone(_map(rawTimeline[i], 'timeline[$i]'), 'timeline[$i]'),
    ];

    final rawCompanies = _list(json['companies'], 'companies');
    final companies = [
      for (var i = 0; i < rawCompanies.length; i++)
        _company(_map(rawCompanies[i], 'companies[$i]'), 'companies[$i]'),
    ];

    final rawLocations = _list(json['locations'], 'locations');
    final locations = [
      for (var i = 0; i < rawLocations.length; i++)
        _location(_map(rawLocations[i], 'locations[$i]'), 'locations[$i]'),
    ];

    final founder = _map(about['founder'], 'about.founder');

    return GroupContent(
      companyId: _str(meta['companyId'], 'meta.companyId'),
      source: _str(meta['source'], 'meta.source'),
      capturedAt: _str(meta['capturedAt'], 'meta.capturedAt'),
      stats: stats,
      about: GroupAbout(
        mission: _bi(about['mission'], 'about.mission'),
        vision: _bi(about['vision'], 'about.vision'),
        founder: GroupFounder(
          name: _bi(founder['name'], 'about.founder.name'),
          role: _bi(founder['role'], 'about.founder.role'),
          quote: _bi(founder['quote'], 'about.founder.quote'),
        ),
        values: values,
        pillars: pillars,
        executionFlow: executionFlow,
        journey: journey,
        industries: industries,
      ),
      timeline: timeline,
      companies: companies,
      contact: GroupContact(
        phone: _str(contact['phone'], 'contact.phone'),
        email: _str(contact['email'], 'contact.email'),
        address: _bi(contact['address'], 'contact.address'),
      ),
      locations: locations,
    );
  }

  GroupStat _stat(Map<String, Object?> m, String p) => GroupStat(
        id: _str(m['id'], '$p.id'),
        value: _int(m['value'], '$p.value'),
        plus: m['plus'] == true,
        label: _bi(m['label'], '$p.label'),
      );

  GroupValue _value(Map<String, Object?> m, String p) => GroupValue(
        title: _bi(m['title'], '$p.title'),
        body: _bi(m['body'], '$p.body'),
      );

  GroupPillar _pillar(Map<String, Object?> m, String p) => GroupPillar(
        title: _bi(m['title'], '$p.title'),
        badge: _bi(m['badge'], '$p.badge'),
        body: _bi(m['body'], '$p.body'),
      );

  ExecutionFlowStep _flowStep(Map<String, Object?> m, String p) =>
      ExecutionFlowStep(
        title: _bi(m['title'], '$p.title'),
        body: _bi(m['body'], '$p.body'),
      );

  JourneyStage _journeyStage(Map<String, Object?> m, String p) =>
      JourneyStage(
        stage: _bi(m['stage'], '$p.stage'),
        detail: _bi(m['detail'], '$p.detail'),
      );

  TimelineMilestone _milestone(Map<String, Object?> m, String p) =>
      TimelineMilestone(
        year: _str(m['year'], '$p.year'),
        title: _bi(m['title'], '$p.title'),
        body: _bi(m['body'], '$p.body'),
      );

  CompanyInfo _company(Map<String, Object?> m, String p) {
    final rawOfferings = _list(m['offerings'], '$p.offerings');
    return CompanyInfo(
      id: _str(m['id'], '$p.id'),
      name: _bi(m['name'], '$p.name'),
      sector: _bi(m['sector'], '$p.sector'),
      tagline: _bi(m['tagline'], '$p.tagline'),
      about: _bi(m['about'], '$p.about'),
      offeringsTitle: _bi(m['offeringsTitle'], '$p.offeringsTitle'),
      offerings: [
        for (var i = 0; i < rawOfferings.length; i++)
          _bi(rawOfferings[i], '$p.offerings[$i]'),
      ],
      url: _str(m['url'], '$p.url'),
      imageAsset: m['imageAsset'] == null
          ? null
          : _str(m['imageAsset'], '$p.imageAsset'),
    );
  }

  GroupLocation _location(Map<String, Object?> m, String p) => GroupLocation(
        id: _str(m['id'], '$p.id'),
        kind: _str(m['kind'], '$p.kind'),
        companyId: _str(m['companyId'], '$p.companyId'),
        name: _bi(m['name'], '$p.name'),
        address: _bi(m['address'], '$p.address'),
        lat: _double(m['lat'], '$p.lat'),
        lng: _double(m['lng'], '$p.lng'),
        source: _str(m['source'], '$p.source'),
      );
}
