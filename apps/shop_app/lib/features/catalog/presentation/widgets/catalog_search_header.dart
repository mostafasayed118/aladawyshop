part of '../pages/catalog_page.dart';

/// Search field with the clear suffix (S-5): the suffix tracks the raw
/// controller text; the query itself arrives debounced via [onChanged].
/// CATALOG-UX round 6: pinned search header — fixed extent (M3 field 56 +
/// 4px breathing top and bottom), opaque surface. The field itself fills
/// the SizedBox, so theme density changes can't overflow the header.
class _SearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onScan;

  static const double _fieldHeight = 56;

  const _SearchHeaderDelegate({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  @override
  double get maxExtent => _fieldHeight + 8;

  @override
  double get minExtent => maxExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: SizedBox(
          height: _fieldHeight,
          child: _SearchField(
            controller: controller,
            onChanged: onChanged,
            onClear: onClear,
            onScan: onScan,
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _SearchHeaderDelegate oldDelegate) =>
      oldDelegate.controller != controller;
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  /// CATALOG-UX round 3: the barcode-scan entry beside the mic.
  final VoidCallback onScan;

  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: str.search,
          prefixIcon: const Icon(Icons.search_rounded),
          // T3: the mic is ALWAYS visible (voice is an entry, never a
          // blocker); the clear suffix still only appears with text.
          // Semantics via the existing clearFilters string (the empty state
          // equates query + filters).
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  tooltip: str.clearFilters,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClear,
                ),
              IconButton(
                tooltip: str.scanTitle,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                onPressed: onScan,
              ),
              const _VoiceButton(),
            ],
          ),
        ),
      ),
    );
  }
}

/// T3: the mic entry — toggles a voice session; primary-tinted while
/// listening so the live state is visible at the entry point itself.
class _VoiceButton extends StatelessWidget {
  const _VoiceButton();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<VoiceSearchCubit, VoiceSearchState>(
      builder: (context, vs) {
        final listening = vs.status == VoiceSearchStatus.listening;
        return IconButton(
          tooltip: str.voiceSearchHint,
          icon: Icon(
            listening ? Icons.mic_rounded : Icons.mic_none_rounded,
            color: listening ? Theme.of(context).colorScheme.primary : null,
          ),
          onPressed: () => context.read<VoiceSearchCubit>().toggle(),
        );
      },
    );
  }
}
