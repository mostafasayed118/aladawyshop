import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../notifications/presentation/widgets/notifications_bell.dart';
import '../cubit/home_cubit.dart';
import '../widgets/companies_strip.dart';
import '../widgets/contact_footer.dart';
import '../widgets/factories_strip.dart';
import '../widgets/hero_section.dart';
import '../widgets/our_work_section.dart';
import '../widgets/stats_grid.dart';
import '../widgets/timeline_section.dart';

/// Home tab of the group portfolio  cinematic one-pager on the bundled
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
  // The ONE page scroll controller  the timeline section couples its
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
      appBar: AdawyAppBar(
        title: str.groupAppName,
        actions: const [NotificationsBell()],
      ),
      body: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          return AsyncStatusView(
            loading: state.status == HomeStatus.loading
                ? const AdawyLoadingView()
                : null,
            failureText: str.groupLoadError,
            failureStyle: Theme.of(context).textTheme.bodyLarge,
            onRetry: () => context.read<HomeCubit>().load(),
            ready: state.status == HomeStatus.ready
                ? _HomeBody(content: state.content!, scroll: _scroll)
                : null,
          );
        },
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
        // Mid-sections (stats/companies/work/timeline/factories) plus the
        // mission paragraph  the hero and contact footer cap themselves
        // internally (UX5), so this single cap covers exactly the uncapped
        // stretchers.
        AdawyContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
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
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                child: Text(
                  content.about.mission.byLocale(locale),
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // PRIVACY-1: discreet entry to the shared privacy policy (the
        // group's about/settings equivalent is this home contact area).
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextButton(
            onPressed: () => context.push('/privacy'),
            child: Text(
              str.privacyTitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
        ContactFooter(contact: content.contact),
      ],
    );
  }
}
