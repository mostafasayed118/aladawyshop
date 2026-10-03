import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';

/// Catalog tab — placeholder skeleton only in the shell commit; the
/// real-structure catalog (search + category chips + responsive grid)
/// replaces this file in the catalog commit.
class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AdawyAppBar(title: context.str.printNavCatalog),
      // enabled:false — a static placeholder (no shimmer ticker), the real
      // page lands in the catalog commit.
      body: const AdawySkeleton(
        enabled: false,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              SizedBox(height: 48),
              Card(
                child: SizedBox(height: 120, width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
