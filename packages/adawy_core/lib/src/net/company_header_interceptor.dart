import 'package:dio/dio.dart';
import 'company_config.dart';

/// Attaches the fixed tenant header on every request.
/// Runs right after auth so the identity pair (who + which company) is
/// complete before retry/logging see the request.
class CompanyHeaderInterceptor extends Interceptor {
  final CompanyConfig config;

  CompanyHeaderInterceptor(this.config);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers[CompanyConfig.headerName] = config.companyId;
    handler.next(options);
  }
}
