part of '../pages/quote_page.dart';

/// Verbatim extract of the quote page's empty-cart state (S-15 G5) — no
/// behavior change. The last submit error (vanish-strip message etc.) stays
/// visible above the empty copy.
class _QuoteEmptyState extends StatelessWidget {
  final String? error;

  const _QuoteEmptyState({required this.error});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final str = context.str;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error != null)
              Text(
                error!,
                textAlign: TextAlign.center,
                style: tt.bodySmall?.copyWith(color: scheme.error),
              ),
            if (error != null) const SizedBox(height: AppSpacing.sm),
            Text(
              str.quoteEmpty,
              textAlign: TextAlign.center,
              style: tt.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
