import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../../../../shared/domain/pack_models.dart';
import '../../../../shared/data/pack_asset_prefixes.dart';
import '../cubit/bag_builder_cubit.dart';
import '../steps/builder_steps.dart';
import 'submit_quote_screen.dart';

/// Bag Builder tab — the 9-step wizard (mirror of aladawypack.com/build):
/// one PageView, progress 01/09, spec summary via an app-bar sheet, and a
/// submit that lands on the in-tab success view.
///
/// Responsive (approved standard):
/// mobile   — wizard alone, spec summary in a bottom sheet (app-bar button)
/// tablet   — wizard + LIVE spec summary side panel
/// desktop  — same two-pane, wizard column capped for comfortable forms
class BagBuilderScreen extends StatefulWidget {
  const BagBuilderScreen({super.key});

  @override
  State<BagBuilderScreen> createState() => _BagBuilderScreenState();
}

class _BagBuilderScreenState extends State<BagBuilderScreen> {
  late final PageController _controller = PageController(keepPage: false);
  int _lastStep = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onStateChanged(BagBuilderState state) {
    if (state.step != _lastStep) {
      _lastStep = state.step;
      if (_controller.hasClients) {
        _controller.animateToPage(
          state.step,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  void _openSummary() {
    final state = context.read<BagBuilderCubit>().state;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SummarySheet(state: state),
    );
  }

  void _startNewQuote() {
    context.read<BagBuilderCubit>().startNewQuote();
    if (_controller.hasClients) _controller.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    // Structural decision (side panel vs bottom sheet) is a WINDOW decision.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    final sidePanel = window != WindowSize.mobile;
    return Scaffold(
      appBar: AdawyAppBar(
        title: context.str.packNavBuilder,
        actions: [
          if (!sidePanel)
            IconButton(
              tooltip: context.str.packSummaryTitle,
              icon: const Icon(Icons.list_alt_rounded),
              onPressed: _openSummary,
            ),
        ],
      ),
      body: BlocConsumer<BagBuilderCubit, BagBuilderState>(
        listener: (_, state) => _onStateChanged(state),
        builder: (context, state) => state.isDone
            ? SubmitQuoteScreen(
                reference: state.submittedRef!,
                onNewQuote: _startNewQuote,
                onHome: () => context.go('/home'),
              )
            : sidePanel
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 7,
                        child: _Wizard(state: state, controller: _controller),
                      ),
                      const VerticalDivider(width: 1),
                      SizedBox(
                        width: 320,
                        child: _SpecPanel(state: state),
                      ),
                    ],
                  )
                : _Wizard(state: state, controller: _controller),
      ),
    );
  }
}

class _Wizard extends StatelessWidget {
  final BagBuilderState state;
  final PageController controller;

  const _Wizard({required this.state, required this.controller});

  static const int _stepCount = 9;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<BagBuilderCubit>();
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final titles = [
      str.packStepLayers,
      str.packStepShape,
      str.packStepSize,
      str.packStepMaterial,
      str.packStepFinish,
      str.packStepExtras,
      str.packStepQuantity,
      str.packStepAbout,
      str.packStepContact,
    ];
    final subtitles = [
      str.packStepLayersSub,
      str.packStepShapeSub,
      str.packStepSizeSub,
      str.packStepMaterialSub,
      str.packStepFinishSub,
      str.packStepExtrasSub,
      str.packStepQuantitySub,
      str.packStepAboutSub,
      str.packStepContactSub,
    ];
    final isLast = state.step == _stepCount - 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        // Desktop panes get wide — cap the form column so option cards stay
        // card-sized instead of stretching across the screen.
        child: AdawyContentWidth(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text('0${state.step + 1}',
                        key: ValueKey(state.step),
                        style: tt.titleLarge?.copyWith(color: scheme.secondary),
                        textDirection: TextDirection.ltr),
                  ),
                  Text(' ${str.packStepOf} 0$_stepCount',
                      style: tt.labelLarge
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: (state.step + 1) / _stepCount),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                  builder: (_, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 4,
                    backgroundColor: scheme.surfaceContainerHighest,
                    color: scheme.secondary,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(titles[state.step], style: tt.headlineSmall),
              const SizedBox(height: 4),
              Text(subtitles[state.step],
                  style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              if (state.spec.product.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${str.packBuilderFrom} ${state.spec.product}'),
                    onDeleted: () => cubit.setProduct(''),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: PageView(
                  controller: controller,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var i = 0; i < _stepCount; i++)
                      SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _page(context, i),
                      ),
                  ],
                ),
              ),
              if (state.submitFailed) ...[
                const SizedBox(height: 8),
                Text(str.packSubmitError,
                    style: tt.bodySmall?.copyWith(color: scheme.error),
                    textAlign: TextAlign.center),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  if (state.step > 0) ...[
                    OutlinedButton(
                      onPressed: cubit.back,
                      child: Text(str.packBack),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed:
                          state.canProceed && !state.isSubmitting
                              ? (isLast ? cubit.submit : cubit.next)
                              : null,
                      child: state.isSubmitting
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: scheme.onPrimaryContainer),
                                ),
                                const SizedBox(width: 8),
                                Text(str.packSubmitting),
                              ],
                            )
                          : Text(isLast ? str.packSubmitCta : str.packNext),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, int step) {
    final cubit = context.read<BagBuilderCubit>();
    final spec = state.spec;
    return switch (step) {
      0 => ChoiceStep(
          options: buildOptions.layers,
          selectedId: spec.layers,
          onSelect: cubit.select),
      1 => ChoiceStep(
          options: buildOptions.shapes,
          selectedId: spec.shape,
          onSelect: cubit.select),
      2 => ChoiceStep(
          options: buildOptions.sizes,
          selectedId: spec.size,
          onSelect: cubit.select),
      3 => ChoiceStep(
          options: buildOptions.materialFamilies,
          selectedId: spec.materialFamily,
          onSelect: cubit.select,
          showHints: true),
      4 => ChoiceStep(
          options: buildOptions.finishes,
          selectedId: spec.finish,
          onSelect: cubit.select),
      5 => ExtrasStep(selected: spec.extras, onToggle: cubit.toggleExtra),
      6 => ChoiceStep(
          options: buildOptions.quantities,
          selectedId: spec.quantity,
          onSelect: cubit.select),
      7 => AboutStep(spec: spec, onChanged: cubit.updateSpec),
      _ => ContactStep(spec: spec, onChanged: cubit.updateSpec),
    };
  }
}

/// Tablet/desktop side panel — product preview (when the wizard was entered
/// "from" a catalog product) above the LIVE spec summary. Rebuilds from the
/// same BagBuilderState the wizard consumes, so it tracks every pick.
class _SpecPanel extends StatelessWidget {
  final BagBuilderState state;

  const _SpecPanel({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    PackProduct? product;
    for (final p in products) {
      if (p.slug == state.spec.product) {
        product = p;
        break;
      }
    }
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (product != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AspectRatio(
                    aspectRatio: 2.4,
                    child: AdawyProductImage(
                      imageUrl: product.imageUrl,
                      assetPrefixes: PackAssetPrefixes.table,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => Container(
                        color: scheme.surfaceContainerHighest,
                        child: Icon(Icons.inventory_2_outlined,
                            color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(product.name(locale), style: tt.titleMedium),
                const SizedBox(height: 16),
              ],
              Text(str.packSummaryTitle, style: tt.titleMedium),
              const SizedBox(height: 12),
              _SummaryRows(state: state),
            ],
          ),
        ),
      ),
    );
  }
}

/// The spec rows — shared by the mobile bottom sheet and the side panel.
class _SummaryRows extends StatelessWidget {
  final BagBuilderState state;

  const _SummaryRows({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    final spec = state.spec;

    String? labelOf(String? id, List<BuildOption> options) {
      if (id == null) return null;
      for (final o in options) {
        if (o.id == id) return o.label(locale);
      }
      return null;
    }

    final separator = locale.startsWith('ar') ? '، ' : ', ';
    final rows = <(String, String)>[
      (str.packStepLayers, labelOf(spec.layers, buildOptions.layers) ?? ''),
      (str.packStepShape, labelOf(spec.shape, buildOptions.shapes) ?? ''),
      (str.packStepSize, labelOf(spec.size, buildOptions.sizes) ?? ''),
      (str.packStepMaterial,
          labelOf(spec.materialFamily, buildOptions.materialFamilies) ?? ''),
      (str.packStepFinish, labelOf(spec.finish, buildOptions.finishes) ?? ''),
      (
        str.packStepExtras,
        spec.extras
            .map((id) => labelOf(id, buildOptions.extras))
            .whereType<String>()
            .join(separator)
      ),
      (str.packStepQuantity, labelOf(spec.quantity, buildOptions.quantities) ?? ''),
      (str.packStepAbout, '${spec.firstName} ${spec.lastName}'.trim()),
      (str.packStepContact,
          [spec.email, spec.phone].where((s) => s.isNotEmpty).join(' · ')),
      (str.packBuilderFrom, spec.product),
    ].where((r) => r.$2.isNotEmpty).toList();

    if (rows.isEmpty) {
      return Text(str.packSummaryEmpty,
          style: tt.bodyMedium?.copyWith(color: scheme.onSurfaceVariant));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, value) in rows) ...[
          Text(label,
              style: tt.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
          Text(value, style: tt.bodyLarge),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _SummarySheet extends StatelessWidget {
  final BagBuilderState state;

  const _SummarySheet({required this.state});

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(str.packSummaryTitle, style: tt.titleLarge),
              const SizedBox(height: 16),
              _SummaryRows(state: state),
            ],
          ),
        ),
      ),
    );
  }
}
