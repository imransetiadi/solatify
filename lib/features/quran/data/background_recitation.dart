import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// Recitation with controls in the notification and on the lock screen.
class BackgroundRecitation {
  const BackgroundRecitation._();

  static const _device = MethodChannel('solatify/android_device');

  /// From Android 12 on, an app in the background may not start its service
  /// for sound again once it gave it up. It then keeps it while paused, so the
  /// recitation can go on after the adhan or a call. The phone does not sleep
  /// meanwhile, so a pause that lasts must be ended.
  static bool staysWhilePaused = false;

  static const int _android12 = 31;

  /// Must run before the first player is created. If it fails, recitation still
  /// works while the app is open.
  static Future<void> init({required String language}) async {
    try {
      await readPhone();
      await JustAudioBackground.init(
        androidNotificationChannelId: 'com.solatify.app.quran_audio',
        androidNotificationChannelName: language == 'en'
            ? 'Qur\'an recitation'
            : 'Murotal Al-Qur\'an',
        // The package allows this only for a service that goes when paused.
        androidNotificationOngoing: !staysWhilePaused,
        androidStopForegroundOnPause: !staysWhilePaused,
        androidNotificationIcon: 'drawable/ic_stat_solatify',
      );
    } catch (e) {
      debugPrint('Background audio init error: $e');
    }
  }

  /// Finds out [staysWhilePaused].
  @visibleForTesting
  static Future<void> readPhone() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final sdk = await _device.invokeMethod<int>('sdk') ?? 0;
      staysWhilePaused = sdk >= _android12;
    } catch (e) {
      debugPrint('Android version unknown: $e');
    }
  }
}
