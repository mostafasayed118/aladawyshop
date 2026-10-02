/// Endpoint + tenant configuration for shop_app (company_id = 'supplies').
///
/// Values arrive at BUILD time via `--dart-define`, so no secret is ever a
/// literal in the repo (see `apps/shop_app/.env.example` for the full set).
/// The publishable/anon key is the only Supabase key allowed client-side —
/// RLS is the security boundary, never the key.
///
/// [demo] points at a host that does not exist: it is the frozen placeholder
/// the app shipped with. [supabase] is the real backend (project
/// `aladawyshop`, org xplufhuviusztfcfhfrz).
class ShopEndpoints {
  final String baseUrl;
  final String pushPath;
  final String pullPath;

  /// PostgREST path for the pull RPC (`get_products_for_company`).
  final String rpcPath;

  /// PostgREST table path for the quotes pull (TASK QUOTES-PULL — no read
  /// RPC exists; RLS `quotes_read`/`quotes_owner_read` is the gate).
  final String quotesPath;

  /// PostgREST table path for the server coupon catalog (SHOP-CLOSE-LOOP —
  /// member-JWT RLS reads; `DioCouponCatalog` is the only consumer).
  final String couponsPath;

  const ShopEndpoints({
    required this.baseUrl,
    required this.pushPath,
    required this.pullPath,
    this.rpcPath = '/rest/v1/rpc/get_products_for_company',
    this.quotesPath = '/rest/v1/quotes',
    this.couponsPath = '/rest/v1/coupons',
  });

  /// Frozen placeholder — no sync backend behind it. Kept so the original
  /// demo wiring still resolves.
  static const demo = ShopEndpoints(
    baseUrl: 'https://sync.adawygroup.com',
    pushPath: '/sync/outbox',
    pullPath: '/sync/pull',
  );

  /// Live Supabase project. The anon key travels in the `apikey` header, not
  /// in the URL, so it is injected by the Dio factory rather than stored here.
  static const supabase = ShopEndpoints(
    baseUrl: 'https://luypziuvhstbqdrfdqkl.supabase.co',
    pushPath: '/functions/v1/push_outbox_batch',
    pullPath: '/rest/v1/rpc/get_products_for_company',
  );
}
