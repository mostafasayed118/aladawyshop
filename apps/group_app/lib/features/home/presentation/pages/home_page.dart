import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_l10n/app_strings_group.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../../../shared/content/group_content_models.dart';
import '../cubit/home_cubit.dart';
import '../widgets/companies_strip.dart';
import '../widgets/contact_footer.dart';
import '../widgets/factories_strip.dart';
import '../widgets/hero_section.dart';
import '../widgets/our_work_section.dart';
import '../widgets/stats_grid.dart';
import '../widgets/timeline_section.dart';

/// Home tab of the group portfolio — cinematic one-pager on the bundled
/// content: hero band, count-up stats, companies preview strip, the
/// scroll-coupled timeline, plants strip, contact footer. One cubit per
/// feature (HomeCubit via GetIt), states are Equatable.
class GroupHomePage extends StatelessWidget {
  const GroupHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<HomeCubit>(
      create: (_) => GetIt.instance<HomeCubit>()..load(),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatefulWidget {
  const _HomeView();

  @override
  State<_HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<_HomeView> {
  // The ONE page scroll controller — the timeline section couples its
  // explode factor to it (pack_app exploder pattern).
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return Scaffold(
      appBar: AdawyAppBar(title: str.groupAppName),
      body: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          switch (state.status) {
            case HomeStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case HomeStatus.failure:
              return _ErrorView(
                onRetry: () => context.read<HomeCubit>().load(),
              );
            case HomeStatus.ready:
              return _HomeBody(content: state.content!, scroll: _scroll);
          }
        },
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.str.groupLoadError,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: Text(context.str.retry)),
        ],
      ),
    );
  }
}

class _HomeBody extends StatelessWidget {
  final GroupContent content;
  final ScrollController scroll;

  const _HomeBody({required this.content, required this.scroll});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final str = context.str;
    return ListView(
      controller: scroll,
      children: [
        GroupHeroSection(
          group: content.companies.firstWhere((c) => c.id == 'group'),
          onContact: () {
            if (!scroll.hasClients) return;
            scroll.animateTo(
              scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: SectionHeader(
            title: str.groupStatsSection,
            count: content.stats.length,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: GroupStatsGrid(stats: content.stats),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: CompaniesStrip(companies: content.companies),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: OurWorkSection(group: content),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: SectionHeader(
            title: str.groupTimelineSection,
            count: content.timeline.length,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            str.groupTimelineSub,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TimelineSection(
            controller: scroll,
            milestones: content.timeline,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: SectionHeader(
            title: str.groupFactoriesSection,
            count: content.locations.length,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: FactoriesStrip(locations: content.locations),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Text(
            content.about.mission.byLocale(locale),
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        ContactFooter(contact: content.contact),
      ],
    );
  }
}
