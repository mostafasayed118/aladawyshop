part of 'print_builder_screen.dart';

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
