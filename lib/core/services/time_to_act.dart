import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android's setting "Time to take action", for people who need longer to
/// read a message and reach its button. Flutter does not pass it on.
class TimeToAct {
  const TimeToAct._();

  static const _device = MethodChannel('solatify/android_device');

  static Duration _asked = Duration.zero;

  /// How long a message with a button stays: [usual], or longer where the
  /// phone is set to it.
  static Duration of(Duration usual) => _asked > usual ? _asked : usual;

  /// At the start, and whenever the app comes back from Android's settings.
  static Future<void> read() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final milliseconds = await _device.invokeMethod<int>('timeToAct') ?? 0;
      _asked = Duration(milliseconds: milliseconds);
    } catch (e) {
      debugPrint('Time to act unknown: $e');
    }
  }
}
