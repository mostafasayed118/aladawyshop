import 'package:flutter/material.dart';

/// KIT-QW W7: the one inline busy spinner — a [size]×[size] square holding a
/// single [CircularProgressIndicator] at [strokeWidth] (2 by default) with an
/// optional [color] override; when null the spinner inherits the ambient
/// colorScheme. Use for small inline waits (busy buttons, banner refresh,
/// list tails); full-surface centered waits stay [AdawyLoadingView].
class AdawyBusyIndicator extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final Color? color;

  const AdawyBusyIndicator({
    super.key,
    required this.size,
    this.strokeWidth = 2,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(strokeWidth: strokeWidth, color: color),
    );
  }
}
