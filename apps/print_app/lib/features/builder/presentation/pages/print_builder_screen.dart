import 'package:adawy_core/adawy_core.dart';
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

part 'print_builder_views.dart';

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
                  SizedBox(
                    width: 320,
                    child: PrintBuilderSpecPanel(state: state),
                  ),
                ],
              )
            : _PrintWizard(state: state, controller: _controller),
      ),
    );
  }
}
