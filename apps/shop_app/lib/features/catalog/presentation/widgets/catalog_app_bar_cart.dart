part of '../pages/catalog_page.dart';

/// AppBar cart entry: badge count over a `push`ed quote page.
class _CartAppBarAction extends StatelessWidget {
  const _CartAppBarAction();

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) => IconButton(
        tooltip: str.quoteTitle,
        icon: Badge(
          isLabelVisible: cart.count > 0,
          label: Text('${cart.count}'),
          child: const Icon(Icons.shopping_cart_outlined),
        ),
        onPressed: () => context.push('/home/quote'),
      ),
    );
  }
}
