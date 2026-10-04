import 'dart:async';

import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../cubit/bag_builder_cubit.dart';
import '../steps/builder_steps.dart';
import 'spec_summary.dart';
import 'submit_quote_screen.dart';

/// Bag Builder tab — the 9-step wizard (mirror of aladawypack.com/build):
/// one PageView, progress 01/09 + tappable step dots, spec summary via an
/// app-bar sheet, and a submit that lands on the in-tab success view.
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
  bool _wasDone = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onStateChanged(BagBuilderState state) {
    // R3 a11y: one medium haptic on the SUCCESS transition (fire-and-forget
    // — the platform channel must never gate the frame or stall tests).
    if (state.isDone && !_wasDone) {
      unawaited(HapticFeedback.mediumImpact());
    }
    _wasDone = state.isDone;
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
      builder: (_) => BuilderSummarySheet(state: state),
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
                  SizedBox(width: 320, child: BuilderSpecPanel(state: state)),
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
                    child: Text(
                      '0${state.step + 1}',
                      key: ValueKey(state.step),
                      style: tt.titleLarge?.copyWith(color: scheme.secondary),
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  Text(
                    ' ${str.packStepOf} 0$_stepCount',
                    style: tt.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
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
              const SizedBox(height: 8),
              _StepDots(
                stepCount: _stepCount,
                current: state.step,
                labels: titles,
                onDotTap: cubit.goTo,
              ),
              const SizedBox(height: 16),
              Text(titles[state.step], style: tt.headlineSmall),
              const SizedBox(height: 4),
              Text(
                subtitles[state.step],
                style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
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
              if (state.failure != null) ...[
                const SizedBox(height: 8),
                Text(
                  str.packSubmitError,
                  style: tt.bodySmall?.copyWith(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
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
                      onPressed: state.canProceed && !state.isSubmitting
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
                                    color: scheme.onPrimaryContainer,
                                  ),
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
        onSelect: cubit.select,
      ),
      1 => ChoiceStep(
        options: buildOptions.shapes,
        selectedId: spec.shape,
        onSelect: cubit.select,
      ),
      2 => ChoiceStep(
        options: buildOptions.sizes,
        selectedId: spec.size,
        onSelect: cubit.select,
      ),
      3 => ChoiceStep(
        options: buildOptions.materialFamilies,
        selectedId: spec.materialFamily,
        onSelect: cubit.select,
        showHints: true,
      ),
      4 => ChoiceStep(
        options: buildOptions.finishes,
        selectedId: spec.finish,
        onSelect: cubit.select,
      ),
      5 => ExtrasStep(selected: spec.extras, onToggle: cubit.toggleExtra),
      6 => ChoiceStep(
        options: buildOptions.quantities,
        selectedId: spec.quantity,
        onSelect: cubit.select,
      ),
      7 => AboutStep(spec: spec, onChanged: cubit.updateSpec),
      _ => ContactStep(spec: spec, onChanged: cubit.updateSpec),
    };
  }
}

/// Tappable progress dots under the 01/09 bar — the visual twin of the
/// counter. A COMPLETED dot jumps back via [BagBuilderCubit.goTo] (that
/// method's documented use) so the user can review earlier answers —
/// selections persist in the spec, so returning forward re-passes the
/// same Next gates. The current step is the elongated pill; upcoming
/// dots are inert (forward navigation must stay gated by validation).
///
/// R3 a11y: each dot's hit area is padded to a ~48px tall target (nine
/// 48px-WIDE targets cannot fit a mobile row, so width stays compact)
/// and every dot carries a Semantics label from the step titles.
class _StepDots extends StatelessWidget {
  final int stepCount;
  final int current;
  final List<String> labels;
  final ValueChanged<int> onDotTap;

  const _StepDots({
    required this.stepCount,
    required this.current,
    required this.labels,
    required this.onDotTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < stepCount; i++)
          _Dot(
            key: ValueKey('builder-dot-$i'),
            filled: i <= current,
            elongated: i == current,
            color: i <= current ? scheme.secondary : scheme.outlineVariant,
            label: labels[i],
            // RTL lesson: dots are positional — the Row mirrors in Arabic
            // the same way the progress bar fills, direction-neutral.
            onTap: i < current ? () => onDotTap(i) : null,
          ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  final bool filled;
  final bool elongated;
  final Color color;
  final String label;
  final VoidCallback? onTap;

  const _Dot({
    super.key,
    required this.filled,
    required this.elongated,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: onTap != null,
      enabled: onTap != null,
      child: GestureDetector(
        // Opaque + padded hit target: an 8px dot alone is untappable.
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: elongated ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: filled ? color : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: color, width: 1),
            ),
          ),
        ),
      ),
    );
  }
}
