import 'package:flutter_test/flutter_test.dart';
import 'package:group_app/shared/utils/launch_external.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  test('allow-listed schemes reach the platform launcher', () async {
    final calls = <Uri>[];
    Future<bool> record(Uri uri, LaunchMode mode) async {
      calls.add(uri);
      return true;
    }

    for (final url in [
      'tel:+201234567890',
      'mailto:hello@example.com',
      'https://example.com/path',
    ]) {
      await launchExternal(url, launcher: record);
    }

    expect(calls.map((uri) => uri.scheme), ['tel', 'mailto', 'https']);
  });

  test('every other scheme is dropped before the launcher', () async {
    var calls = 0;
    Future<bool> record(Uri uri, LaunchMode mode) async {
      calls++;
      return true;
    }

    for (final url in [
      'http://example.com',
      'javascript:alert(1)',
      'intent://scan/#Intent;scheme=zxing;end',
      'myapp://open',
      'file:///etc/passwd',
    ]) {
      await launchExternal(url, launcher: record);
    }

    expect(calls, 0);
  });

  test('the scheme check is case-insensitive', () async {
    var calls = 0;
    Future<bool> record(Uri uri, LaunchMode mode) async {
      calls++;
      return true;
    }

    await launchExternal('HTTPS://EXAMPLE.COM', launcher: record);
    expect(calls, 1);
  });

  test('a launcher failure stays silent', () async {
    Future<bool> boom(Uri uri, LaunchMode mode) async =>
        throw Exception('target app missing');

    await expectLater(
      launchExternal('https://example.com', launcher: boom),
      completes,
    );
  });
}
