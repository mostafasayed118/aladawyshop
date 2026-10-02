import 'package:adawy_core/adawy_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeReader implements DeviceInfoReader {
  @override
  Future<String> readLabel() async => 'Android 15 (Pixel 8)';
}

void main() {
  test(
    'getDeviceLabel delegates to the injected reader (no channels)',
    () async {
      final service = DeviceInfoService(reader: _FakeReader());
      expect(await service.getDeviceLabel(), 'Android 15 (Pixel 8)');
    },
  );
}
