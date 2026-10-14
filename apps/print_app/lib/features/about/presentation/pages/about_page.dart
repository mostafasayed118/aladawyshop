import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../injection.dart';
import '../../../notifications/presentation/cubit/print_notifications_cubit.dart';
import '../../../notifications/presentation/widgets/print_notifications_bell.dart';

/// About tab  story + vision (short-form; the full company profile joins
/// with a later phase, pack_app phase-2 shape is the template).
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(
        title: str.printNavAbout,
        // NOTIF 2B-3: the notifications bell lives HERE (About), not on
        // home  this page hosts the admin console's discreet entry
        // (printAdminEntry → /admin below), so it is the admin's surface;
        // home is the public marketing page. Guard: tests compose PrintApp
        // without initDI (router's PrintRepository precedent)  an
        // unregistered locator renders nothing, the real app always has
        // the registration. The bell itself renders nothing while
        // signed-out (its own cubit posture).
        actions: [
          if (sl.isRegistered<PrintNotificationsCubit>())
            BlocProvider.value(
              value: sl<PrintNotificationsCubit>(),
              child: const PrintNotificationsBell(),
            ),
        ],
      ),
      // Long-form page  capped at the wide breakpoint instead of stretching.
      body: AdawyContentWidth(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: str.printAboutStoryTitle),
              const SizedBox(height: 8),
              Text(str.printAboutStoryP1, style: tt.bodyMedium),
              const SizedBox(height: 16),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      str.printAboutVisionLabel,
                      style: tt.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(str.printAboutVision, style: tt.titleMedium),
                  ],
                ),
              ),
              // Discreet entry to the admin console (pushed full-screen).
              TextButton(
                onPressed: () => context.push('/admin'),
                child: Text(str.printAdminEntry, style: tt.bodySmall),
              ),
              // PRIVACY-2: the shared privacy policy (same discreet-entry
              // shape; pushed full-screen via the top-level /privacy route).
              TextButton(
                onPressed: () => context.push('/privacy'),
                child: Text(str.privacyTitle, style: tt.bodySmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
