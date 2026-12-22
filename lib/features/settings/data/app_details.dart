import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Which build of the app runs, and on what phone.
class AppDetails {
  const AppDetails({required this.version, required this.device});

  static const channel = MethodChannel('solatify/android_device');

  /// With the build number, the only part that differs between release
  /// candidates: "1.0.0 (4)".
  final String version;

  /// "Android 14, Xiaomi 23021RAA2Y", or empty when the phone does not say.
  final String device;

  static Future<AppDetails> load() async {
    final package = await PackageInfo.fromPlatform();
    return AppDetails(
      version: package.buildNumber.isEmpty
          ? package.version
          : '${package.version} (${package.buildNumber})',
      device: await _device(),
    );
  }

  static Future<String> _device() async {
    if (kIsWeb) return 'Web';
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await channel.invokeMethod<String>('describe') ?? '';
      }
      return '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    } catch (e) {
      debugPrint('Device unknown: $e');
      return '';
    }
  }
}
