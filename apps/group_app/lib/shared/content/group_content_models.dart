/// Typed offline content for the group portfolio app — extracted verbatim
/// from adawygroup.com (EN + AR) on 2026-09-30 (see group_content.json
/// `meta.source`). Widgets never parse JSON: they receive these models from
/// [GroupContentRepository]. AR/EN selection mirrors AppStrings.isAr.
class BiText {
  final String ar;
  final String en;
  const BiText({required this.ar, required this.en});

  String byLocale(String locale) =>
      locale.toLowerCase().startsWith('ar') ? ar : en;
}

/// One "scale" number strip entry (id-stable so G2 can pin layout).
class GroupStat {
  final String id;
  final int value;
  final bool plus;
  final BiText label;
  const GroupStat({
    required this.id,
    required this.value,
    required this.plus,
    required this.label,
  });
}

class GroupValue {
  final BiText title;
  final BiText body;
  const GroupValue({required this.title, required this.body});
}

class GroupPillar {
  final BiText title;
  final BiText badge;
  final BiText body;
  const GroupPillar({
    required this.title,
    required this.badge,
    required this.body,
  });
}

class ExecutionFlowStep {
  final BiText title;
  final BiText body;
  const ExecutionFlowStep({required this.title, required this.body});
}

class JourneyStage {
  final BiText stage;
  final BiText detail;
  const JourneyStage({required this.stage, required this.detail});
}

class GroupFounder {
  final BiText name;
  final BiText role;
  final BiText quote;
  const GroupFounder({
    required this.name,
    required this.role,
    required this.quote,
  });
}

class GroupAbout {
  final BiText mission;
  final BiText vision;
  final GroupFounder founder;
  final List<GroupValue> values;
  final List<GroupPillar> pillars;
  final List<ExecutionFlowStep> executionFlow;
  final List<JourneyStage> journey;
  final List<BiText> industries;
  const GroupAbout({
    required this.mission,
    required this.vision,
    required this.founder,
    required this.values,
    required this.pillars,
    required this.executionFlow,
    required this.journey,
    required this.industries,
  });
}

/// One timeline milestone. `year` is '1971'..'2020' or the literal
/// 'present' (site renders "Present"/"اليوم") — always sorts last.
class TimelineMilestone {
  final String year;
  final BiText title;
  final BiText body;
  const TimelineMilestone({
    required this.year,
    required this.title,
    required this.body,
  });
}

/// One ecosystem company. The site claims ten public companies but only
/// six subsidiaries + the group are published today; the rest have no
/// public page yet and so have no entry here (site = source of truth).
class CompanyInfo {
  final String id;
  final BiText name;
  final BiText sector;
  final BiText tagline;
  final BiText about;
  final BiText offeringsTitle;
  final List<BiText> offerings;
  final String url;
  final String? imageAsset;
  const CompanyInfo({
    required this.id,
    required this.name,
    required this.sector,
    required this.tagline,
    required this.about,
    required this.offeringsTitle,
    required this.offerings,
    required this.url,
    required this.imageAsset,
  });
}

class GroupContact {
  final String phone;
  final String email;
  final BiText address;
  const GroupContact({
    required this.phone,
    required this.email,
    required this.address,
  });
}

class GroupLocation {
  final String id;
  final String kind; // 'hq' | 'plant'
  final String companyId;
  final BiText name;
  final BiText address;
  final double lat;
  final double lng;
  final String source;
  const GroupLocation({
    required this.id,
    required this.kind,
    required this.companyId,
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
    required this.source,
  });
}

/// Root aggregate — everything the portfolio UI will ever show.
class GroupContent {
  final String companyId;
  final String source;
  final String capturedAt;
  final List<GroupStat> stats;
  final GroupAbout about;
  final List<TimelineMilestone> timeline;
  final List<CompanyInfo> companies;
  final GroupContact contact;
  final List<GroupLocation> locations;
  const GroupContent({
    required this.companyId,
    required this.source,
    required this.capturedAt,
    required this.stats,
    required this.about,
    required this.timeline,
    required this.companies,
    required this.contact,
    required this.locations,
  });
}
