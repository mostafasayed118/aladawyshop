import 'package:adawy_core/adawy_core.dart';
import 'package:adawy_l10n/app_strings_print.dart';
import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_options.dart';
import '../cubit/print_quote_cubit.dart';
import '../steps/print_builder_steps.dart';
import '../widgets/print_step_progress_header.dart';
import 'print_spec_summary.dart';

/// Print quote wizard tab — 5 steps (paper → size → finish → quantity →
/// merged contact), driven by the id-keyed [PrintQuoteCubit] over
/// [printOptionGroups]: one PageView, progress 01/05, spec summary via an
/// app-bar sheet (mobile) or a live side panel (tablet/desktop), and a
/// submit that lands on the in-tab success view (pack APPROVED deviation:
/// view swap, not a pushed route — mirror of bag_builder_screen).
class PrintBuilderScreen extends StatefulWidget {
  const PrintBuilderScreen({super.key});

  @override
  State<PrintBuilderScreen> createState() => _PrintBuilderScreenState();
}

class _PrintBuilderScreenState extends State<PrintBuilderScreen> {
  late final PageController _controller = PageController(keepPage: false);
  int _lastStep = 0;
  bool _wasDone = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onStateChanged(PrintQuoteState state) {
    // R3 a11y: one medium haptic on the SUCCESS transition (fire-and-forget
    // — the platform channel must never gate the frame or stall tests).
    if (state.isDone && !_wasDone) {
      AdawyHaptics.success();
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
    final state = context.read<PrintQuoteCubit>().state;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PrintBuilderSummarySheet(state: state),
    );
  }

  void _startNewQuote() {
    context.read<PrintQuoteCubit>().startNewQuote();
    if (_controller.hasClients) _controller.jumpToPage(0);
  }

  @override
  Widget build(BuildContext context) {
    // Structural decision (side panel vs bottom sheet) is a WINDOW decision.
    final window = AppBreakpoints.windowOf(MediaQuery.sizeOf(context).width);
    final sidePanel = window != WindowSize.mobile;
    return Scaffold(
      appBar: AdawyAppBar(
        title: context.str.printNavBuilder,
        actions: [
          if (!sidePanel)
            IconButton(
              tooltip: context.str.printSummaryTitle,
              icon: const Icon(Icons.list_alt_rounded),
              onPressed: _openSummary,
            ),
        ],
      ),
      body: BlocConsumer<PrintQuoteCubit, PrintQuoteState>(
        listener: (_, state) => _onStateChanged(state),
        builder: (context, state) => state.isDone
            ? _PrintSuccessBody(
                state: state,
                onNewQuote: _startNewQuote,
                onHome: () => context.go('/home'),
              )
            : sidePanel
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 7,
                    child: _PrintWizard(state: state, controller: _controller),
                  ),
                  const VerticalDivider(width: 1),
                  SizedBox(width: 320, child: PrintBuilderSpecPanel(state: state)),
                ],
              )
            : _PrintWizard(state: state, controller: _controller),
      ),
    );
  }
}

/// In-tab success view swap — the SHARED kit [SubmitSuccessView] with this
/// flow's icon + strings (the print fork ended PRINT-BACKEND-SEAM). Copy
/// says only that the REQUEST was sent; nothing implies a human received it.
class _PrintSuccessBody extends StatelessWidget {
  final PrintQuoteState state;
  final VoidCallback onNewQuote;
  final VoidCallback onHome;

  const _PrintSuccessBody({
    required this.state,
    required this.onNewQuote,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return SubmitSuccessView(
      icon: Icons.check_circle_rounded,
      title: str.printSuccessTitle,
      body: str.printSuccessBody,
      refLabel: str.printSuccessRef,
      reference: state.submittedRef!,
      primaryLabel: str.printSuccessNewQuote,
      onPrimary: onNewQuote,
      secondaryLabel: str.printSuccessHome,
      onSecondary: onHome,
    );
  }
}

class _PrintWizard extends StatelessWidget {
  final PrintQuoteState state;
  final PageController controller;

  const _PrintWizard({required this.state, required this.controller});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PrintQuoteCubit>();
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final stepCount = PrintQuoteState.stepCount;
    final titles = [
      str.printStepPaper,
      str.printStepSize,
      str.printStepFinish,
      str.printStepQuantity,
      str.printStepContact,
    ];
    final subtitles = [
      str.printStepPaperSub,
      str.printStepSizeSub,
      str.printStepFinishSub,
      str.printStepQuantitySub,
      str.printStepContactSub,
    ];
    final isLast = state.step == stepCount - 1;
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
              PrintStepProgressHeader(step: state.step, stepCount: stepCount),
              const SizedBox(height: 16),
              Text(titles[state.step], style: tt.headlineSmall),
              const SizedBox(height: 4),
              Text(
                subtitles[state.step],
                style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (state.spec.fromProduct.isNotEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${str.printBuilderFrom} ${state.spec.fromProduct}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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
                    for (var i = 0; i < stepCount; i++)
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
                  // Stable code → localized copy (PRINT-BACKEND-SEAM):
                  // server keeps the legacy generic fallback getter.
                  switch (state.failure!.code) {
                    EdgeSubmitErrorCode.network => str.printSubmitNetwork,
                    EdgeSubmitErrorCode.rateLimited =>
                      str.printSubmitRateLimited,
                    EdgeSubmitErrorCode.rejected => str.printSubmitRejected,
                    EdgeSubmitErrorCode.server => str.printSubmitError,
                  },
                  style: tt.bodySmall?.copyWith(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
                // Explicit retry on the existing failure surface — submit
                // only fires from the contact step (earlier steps keep the
                // text-only error; next() clears it via clearFailure).
                if (isLast)
                  TextButton(
                    onPressed: state.isSubmitting ? null : cubit.submit,
                    child: Text(str.commonRetry),
                  ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  if (state.step > 0) ...[
                    OutlinedButton(
                      onPressed: cubit.back,
                      child: Text(str.printBack),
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
                                Text(str.printSubmitting),
                              ],
                            )
                          : Text(isLast ? str.printSubmitCta : str.printNext),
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

  /// Data-driven page resolver: the merged contact step trails the option
  /// groups; every option page keys off the group's ID, not its index.
  Widget _page(BuildContext context, int step) {
    final cubit = context.read<PrintQuoteCubit>();
    final spec = state.spec;
    if (step >= printOptionGroups.length) {
      return PrintContactStep(state: state, onChanged: cubit.updateSpec);
    }
    final group = printOptionGroups[step];
    final selectedId = switch (group.id) {
      'paper' => spec.paper,
      'size' => spec.size,
      'finish' => spec.finish,
      _ => spec.quantity,
    };
    final grid = PrintChoiceStep(
      options: group.options,
      selectedId: selectedId,
      onSelect: cubit.select,
    );
    if (group.id == 'size' && spec.size == 'custom') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          grid,
          const SizedBox(height: 12),
          PrintValidatedTextField(
            key: const ValueKey('printCustomSizeField'),
            label: context.str.printCustomSizeLabel,
            hint: context.str.printCustomSizeHint,
            value: spec.customSizeText ?? '',
            valid: state.customSizeTextValid,
            errorText: context.str.printErrRequired,
            onChanged: cubit.setCustomSizeText,
          ),
        ],
      );
    }
    return grid;
  }
}
