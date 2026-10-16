import 'package:flutter/material.dart';

/// The builder spec-panel scaffold (W6a): a surface-colored side panel that
/// hosts a live spec summary beside a wizard.
///
/// Extracted from the byte-identical pack `BuilderSpecPanel` and print
/// `PrintBuilderSpecPanel` scaffolds. The kit owns the SCAFFOLD only: the
/// apps keep their app-specific preview content and row COMPUTATION and pass
/// them in. [leading] widgets render as-is (e.g. a product preview); when
/// non-empty a 16px gap follows before the title.
class AdawySpecPanel extends StatelessWidget {
  final String title;

  /// Optional block rendered above the title, in order (preview widgets).
  final List<Widget> leading;

  /// The rows widget below the title.
  final Widget child;

  const AdawySpecPanel({
    super.key,
    required this.title,
    this.leading = const [],
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerLowest,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...leading,
              if (leading.isNotEmpty) const SizedBox(height: 16),
              Text(title, style: tt.titleMedium),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
