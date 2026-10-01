/// Tenant identity for the group portfolio app: this binary IS the tenant
/// (multitenancy.md §5) — company_id='group', never read from a route.
///
/// Supabase values (url / anon key) arrive with the chat backend task —
/// none today, scaffold only.
class AppConfig {
  final String companyId;
  const AppConfig({this.companyId = 'group'});
}
