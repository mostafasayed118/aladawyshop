/// Fixed tenant identity for one company app.
///
/// Injected once at startup (e.g. `CompanyConfig('supplies')` in shop_app).
/// Never read from remote config, env, or user input — the app binary IS the
/// tenant. Validation rejects anything that is not a lowercase slug so a typo
/// fails fast at startup instead of leaking as a 403 at sync time.
class CompanyConfig {
  /// Header carrying the tenant on every API call (enforced server-side:
  /// 403 when outside the caller's `user_companies` membership).
  static const headerName = 'X-Company-ID';

  static final _slug = RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$');

  final String companyId;

  CompanyConfig(this.companyId) {
    if (companyId.isEmpty) {
      throw ArgumentError.value(companyId, 'companyId', 'must not be empty');
    }
    if (!_slug.hasMatch(companyId)) {
      throw ArgumentError.value(
        companyId,
        'companyId',
        'must be a lowercase slug (a-z, 0-9, dashes), e.g. "supplies"',
      );
    }
  }
}
