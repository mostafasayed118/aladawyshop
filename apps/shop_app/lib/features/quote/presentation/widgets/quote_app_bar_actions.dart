part of '../pages/quote_page.dart';

/// Verbatim extract of the quote page AppBar actions row (clear-all / PDF
/// preview / share) — no behavior change. The callbacks are the page's own
/// undo/PDF methods; [pdfBusy] and [wholesale] ride in from the page build
/// (which already rebuilds on both).
class _QuoteAppBarActions extends StatelessWidget {
  final bool pdfBusy;
  final bool wholesale;
  final void Function(CartCubit cubit) onClearAll;
  final Future<void> Function(CartCubit cubit, bool wholesale) onPreviewPdf;
  final Future<void> Function(CartCubit cubit, bool wholesale) onSharePdf;

  const _QuoteAppBarActions({
    required this.pdfBusy,
    required this.wholesale,
    required this.onClearAll,
    required this.onPreviewPdf,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) {
        final cubit = context.read<CartCubit>();
        final disabled = cart.lines.isEmpty || pdfBusy;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // CATALOG-UX round 5 / S-11: clear-all with a one-tap
            // undo — the pre-clear lines return via addQty (captured
            // quantities already satisfy the floors).
            IconButton(
              tooltip: str.cartClearAll,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: cart.lines.isEmpty
                  ? null
                  : () => onClearAll(cubit),
            ),
            IconButton(
              tooltip: str.pdfPreview,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: disabled
                  ? null
                  : () => onPreviewPdf(cubit, wholesale),
            ),
            IconButton(
              tooltip: str.pdfShare,
              icon: const Icon(Icons.share_outlined),
              onPressed: disabled
                  ? null
                  : () => onSharePdf(cubit, wholesale),
            ),
          ],
        );
      },
    );
  }
}
