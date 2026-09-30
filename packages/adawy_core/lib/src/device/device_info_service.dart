import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

/// Sync-log / support label — platform + model only, never PII (no serials,
/// no IDs, no fingerprint fields).
///
/// Separated into [DeviceInfoService] + [DeviceInfoReader] so tests inject a
/// fake reader instead of touching platform channels.
abstract class DeviceInfoReader {
  Future<String> readLabel();
}

/// Real reader — talks to `device_info_plus`, degrades to the OS name.
class PlatformDeviceInfoReader implements DeviceInfoReader {
  final DeviceInfoPlugin _plugin;
  PlatformDeviceInfoReader([DeviceInfoPlugin? plugin])
      : _plugin = plugin ?? DeviceInfoPlugin();

  @override
  Future<String> readLabel() async {
    try {
      if (Platform.isAndroid) {
        final info = await _plugin.androidInfo;
        return 'Android ${info.version.release} (${info.model})';
      }
      if (Platform.isIOS) {
        final info = await _plugin.iosInfo;
        return 'iOS ${info.systemVersion} (${info.utsname.machine})';
      }
      return Platform.operatingSystem;
    } catch (_) {
      return Platform.operatingSystem;
    }
  }
}

/// UI-free facade — no widgets may depend on this (logs/support only).
class DeviceInfoService {
  final DeviceInfoReader _reader;
  DeviceInfoService({DeviceInfoReader? reader})
      : _reader = reader ?? PlatformDeviceInfoReader();

  Future<String> getDeviceLabel() => _reader.readLabel();
}
