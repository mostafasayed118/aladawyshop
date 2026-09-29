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

  const ShopEndpoints({
    required this.baseUrl,
    required this.pushPath,
    required this.pullPath,
    this.rpcPath = '/rest/v1/rpc/get_products_for_company',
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
  ///
  /// [pushPath] intentionally keeps the placeholder: the push RPC/Edge Function
  /// is Task 5 and does not exist yet, so no server URL is invented here.
  static const supabase = ShopEndpoints(
    baseUrl: 'https://luypziuvhstbqdrfdqkl.supabase.co',
    pushPath: '/sync/outbox',
    pullPath: '/rest/v1/rpc/get_products_for_company',
  );
}
