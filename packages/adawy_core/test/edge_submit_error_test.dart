import 'package:adawy_core/adawy_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coverage for the quote-submission seam's stable error codes
/// (PRINT-BACKEND-SEAM). Pure mapper tests — the HTTP-level behavior
/// (statuses, unwrapping) is contract-tested in print_app
/// (print_api_client_test.dart) where the mock adapter dev-dep lives.
void main() {
  RequestOptions ro(String path) => RequestOptions(path: path);

  DioException dioEx({required DioExceptionType type, int? statusCode}) =>
      DioException(
        requestOptions: ro('/print-quote'),
        type: type,
        response: statusCode == null
            ? null
            : Response<void>(
                requestOptions: ro('/print-quote'),
                statusCode: statusCode,
              ),
      );

  group('edgeSubmitErrorCode', () {
    test('422 → rejected (validation/honeypot)', () {
      expect(
        edgeSubmitErrorCode(
          dioEx(type: DioExceptionType.badResponse, statusCode: 422),
        ),
        EdgeSubmitErrorCode.rejected,
      );
    });

    test('429 → rateLimited (per-IP limiter)', () {
      expect(
        edgeSubmitErrorCode(
          dioEx(type: DioExceptionType.badResponse, statusCode: 429),
        ),
        EdgeSubmitErrorCode.rateLimited,
      );
    });

    test('connectionError with NO response → network', () {
      expect(
        edgeSubmitErrorCode(dioEx(type: DioExceptionType.connectionError)),
        EdgeSubmitErrorCode.network,
      );
    });

    test('connectionTimeout with NO response → network', () {
      expect(
        edgeSubmitErrorCode(dioEx(type: DioExceptionType.connectionTimeout)),
        EdgeSubmitErrorCode.network,
      );
    });

    test('receiveTimeout → network', () {
      expect(
        edgeSubmitErrorCode(dioEx(type: DioExceptionType.receiveTimeout)),
        EdgeSubmitErrorCode.network,
      );
    });

    test(
      'status codes win over the exception type (429 via cancel-ish type)',
      () {
        // A limiter 429 may arrive wrapped in a non-badResponse type — the
        // explicit status check must fire first.
        expect(
          edgeSubmitErrorCode(
            dioEx(type: DioExceptionType.unknown, statusCode: 429),
          ),
          EdgeSubmitErrorCode.rateLimited,
        );
      },
    );

    test('400 badResponse (response present, not 422/429) → server', () {
      expect(
        edgeSubmitErrorCode(
          dioEx(type: DioExceptionType.badResponse, statusCode: 400),
        ),
        EdgeSubmitErrorCode.server,
      );
    });

    test('500 badResponse → server', () {
      expect(
        edgeSubmitErrorCode(
          dioEx(type: DioExceptionType.badResponse, statusCode: 500),
        ),
        EdgeSubmitErrorCode.server,
      );
    });

    test('FormatException (missing reference key) → server', () {
      expect(
        edgeSubmitErrorCode(const FormatException('missing reference')),
        EdgeSubmitErrorCode.server,
      );
    });

    test('any non-Dio throw → server', () {
      expect(
        edgeSubmitErrorCode(StateError('boom')),
        EdgeSubmitErrorCode.server,
      );
    });
  });
}
