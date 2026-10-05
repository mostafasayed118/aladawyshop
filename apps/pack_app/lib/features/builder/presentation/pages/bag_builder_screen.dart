import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/data/mock_data.dart';
import '../cubit/bag_builder_cubit.dart';
import '../steps/builder_steps.dart';
import 'spec_summary.dart';
import 'submit_quote_screen.dart';

part 'bag_builder_wizard.dart';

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

