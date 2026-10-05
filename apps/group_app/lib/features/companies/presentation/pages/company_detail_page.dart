import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/content/catalog_models.dart';
import '../../../../shared/content/group_content_models.dart';
import '../../../../shared/utils/launch_external.dart';
import '../../../../shared/widgets/async_status_view.dart';
import '../../../catalog/presentation/cubit/catalog_cubit.dart';
import '../../../catalog/presentation/widgets/product_card.dart';
import '../../../home/presentation/widgets/contact_footer.dart';
import '../../../home/presentation/widgets/factories_strip.dart';
import '../cubit/companies_cubit.dart';

part 'company_detail_view.dart';

/// Pushed company-detail route (/company/:id): hero band, story,
/// offerings, the company's product strip (pack/supplies only), the
/// company's own locations, the shared contact band, share. Resolves its
/// [CompanyInfo] from CompaniesCubit; an unknown id renders a 404 view
/// (content is async, so the router itself can't 404 here).
class CompanyDetailPage extends StatelessWidget {
  final String companyId;

  const CompanyDetailPage({super.key, required this.companyId});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<CompaniesCubit>(
          create: (_) => GetIt.instance<CompaniesCubit>()..load(),
        ),
        BlocProvider<CatalogCubit>(
          create: (_) => GetIt.instance<CatalogCubit>()..load(),
        ),
      ],
      child: _CompanyDetailView(companyId: companyId),
    );
  }
}
