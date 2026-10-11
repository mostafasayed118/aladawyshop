/// Endpoint + tenant configuration for shop_app (company_id = 'supplies').
///
/// Values arrive at BUILD time via `--dart-define`, so no secret is ever a
/// literal in the repo (see `apps/shop_app/.env.example` for the full set).
/// The publishable/anon key is the only Supabase key allowed client-side —
/// RLS is the security boundary, never the key.
///
/// The base URL is NOT stored here: it comes from `SupabaseConfig`
/// (`ShopSupabaseConfig.resolve()`), so a build without its dart-defines
/// fails closed instead of shipping a placeholder host.
class ShopEndpoints {
  final String baseUrl;
  final String pushPath;
  final String pullPath;

  /// PostgREST path for the pull RPC (`get_products_for_company`).
  final String rpcPath;

  /// PostgREST table path for the quotes pull (TASK QUOTES-PULL  no read
  /// RPC exists; RLS `quotes_read`/`quotes_owner_read` is the gate).
  final String quotesPath;

  /// PostgREST table path for the server coupon catalog (SHOP-CLOSE-LOOP —
  /// member-JWT RLS reads; `DioCouponCatalog` is the only consumer).
  final String couponsPath;

  /// PostgREST table path for the notifications cache sync (NOTIF N-DATA —
  /// RLS `user_id = auth.uid()` is the gate; `DioNotificationsTransport` is
  /// the only consumer).
  final String notificationsPath;

  /// PostgREST RPC path for the notifications read receipt (NOTIF N-DATA —
  /// `mark_notifications_read(p_ids uuid[])`, authenticated execute,
  /// user_id hard-pinned inside).
  final String notificationsMarkReadPath;

  /// PostgREST table path for the server-declared minimum version
  /// (TIPS-4 force-update — anon-readable RLS read; the gate's
  /// `DioMinVersionTransport` is the only consumer).
  final String minVersionsPath;

  const ShopEndpoints({
    required this.baseUrl,
    required this.pushPath,
    required this.pullPath,
    this.rpcPath = '/rest/v1/rpc/get_products_for_company',
    this.quotesPath = '/rest/v1/quotes',
    this.couponsPath = '/rest/v1/coupons',
    this.notificationsPath = '/rest/v1/notifications',
    this.notificationsMarkReadPath =
        '/rest/v1/rpc/mark_notifications_read',
    this.minVersionsPath = '/rest/v1/app_min_versions',
  });

  /// Live Supabase endpoints for the given project base URL. The anon key
  /// travels in the `apikey` header, not in the URL, so it is injected by
  /// the Dio factory rather than stored here.
  static ShopEndpoints supabase(String baseUrl) => ShopEndpoints(
    baseUrl: baseUrl,
    pushPath: '/functions/v1/push_outbox_batch',
    pullPath: '/rest/v1/rpc/get_products_for_company',
  );
}
