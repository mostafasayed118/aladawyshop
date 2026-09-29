/// Endpoint + tenant configuration for shop_app (company_id = 'supplies').
///
/// DEMO-ONLY values: no sync backend exists yet — the transports are wired
/// but nothing triggers them (triggers land in T10; real Supabase wiring
/// replaces [ShopEndpoints.demo] then). Production secrets arrive via
/// `envied`, never as literals (T13).
class ShopEndpoints {
  final String baseUrl;
  final String pushPath;
  final String pullPath;

  const ShopEndpoints({
    required this.baseUrl,
    required this.pushPath,
    required this.pullPath,
  });

  static const demo = ShopEndpoints(
    baseUrl: 'https://sync.adawygroup.com',
    pushPath: '/sync/outbox',
    pullPath: '/sync/pull',
  );
}
