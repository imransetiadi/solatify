import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class PrayerWidgetPayload {
  const PrayerWidgetPayload({
    required this.nextPrayerName,
    required this.nextPrayerTimeLabel,
    required this.countdownLabel,
    required this.locationLabel,
    required this.hijriLabel,
    this.schedule = '',
    this.days = '',
    this.countdownFormat = '',
    this.expiredLabel = '',
  });

  factory PrayerWidgetPayload.empty() {
    return const PrayerWidgetPayload(
      nextPrayerName: '-',
      nextPrayerTimeLabel: '--:--',
      countdownLabel: '--:--',
      locationLabel: 'Solatify',
      hijriLabel: 'Jadwal salat',
    );
  }

  final String nextPrayerName;
  final String nextPrayerTimeLabel;
  final String countdownLabel;
  final String locationLabel;
  final String hijriLabel;

  /// The prayers of today and the days after it, encoded as
  /// `name|epochMillis|HH:mm` entries joined by `;`, with an empty entry
  /// between one day's Isha and the next Fajr. Native widgets use it to pick
  /// the next prayer and run their own live countdown, so the app does not have
  /// to push a new countdown string every second.
  final String schedule;

  /// The days covered by [schedule], encoded as `startMillis|Hijri date`
  /// entries joined by `;`. A day starts at midnight in the prayer location.
  final String days;

  /// Words around the native countdown, which replaces `%s`.
  final String countdownFormat;

  /// Shown instead of a prayer once every time in [schedule] has passed:
  /// the app was not opened for days, or the sun does not rise or not set.
  final String expiredLabel;

  Map<String, String> toMap() {
    return {
      'nextPrayerName': nextPrayerName,
      'nextPrayerTimeLabel': nextPrayerTimeLabel,
      'countdownLabel': countdownLabel,
      'locationLabel': locationLabel,
      'hijriLabel': hijriLabel,
      'schedule': schedule,
      'days': days,
      'countdownFormat': countdownFormat,
      'expiredLabel': expiredLabel,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is PrayerWidgetPayload &&
        other.nextPrayerName == nextPrayerName &&
        other.nextPrayerTimeLabel == nextPrayerTimeLabel &&
        other.countdownLabel == countdownLabel &&
        other.locationLabel == locationLabel &&
        other.hijriLabel == hijriLabel &&
        other.schedule == schedule &&
        other.days == days &&
        other.countdownFormat == countdownFormat &&
        other.expiredLabel == expiredLabel;
  }

  @override
  int get hashCode => Object.hash(
    nextPrayerName,
    nextPrayerTimeLabel,
    countdownLabel,
    locationLabel,
    hijriLabel,
    schedule,
    days,
    countdownFormat,
    expiredLabel,
  );
}

class AndroidPrayerWidgetService {
  AndroidPrayerWidgetService({MethodChannel? channel})
    : _channel = channel ?? AndroidPrayerWidgetService.channel;

  static const channel = MethodChannel('solatify/android_prayer_widget');

  final MethodChannel _channel;

  Future<bool> sync(PrayerWidgetPayload payload) async {
    try {
      final synced = await _channel.invokeMethod<bool>(
        'syncPrayerWidget',
        payload.toMap(),
      );
      return synced ?? false;
    } catch (error, stackTrace) {
      debugPrint('Prayer widget sync failed: $error\n$stackTrace');
      return false;
    }
  }
}
