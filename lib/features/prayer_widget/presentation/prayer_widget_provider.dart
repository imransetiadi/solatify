import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter/foundation.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_widget/domain/android_prayer_widget_service.dart';
import 'package:solatify/features/prayer_widget/domain/ios_prayer_widget_service.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

final androidPrayerWidgetServiceProvider = Provider<AndroidPrayerWidgetService>(
  (ref) => AndroidPrayerWidgetService(),
);

final iosPrayerWidgetServiceProvider = Provider<IosPrayerWidgetService>(
  (ref) => IosPrayerWidgetService(),
);

/// Keeps the home-screen widget up to date for as long as the app runs,
/// whichever screen is open. It also sends once at every start, even when
/// nothing changed, because that is what moves the days of prayer times stored
/// in the widget forward.
final prayerWidgetSyncProvider = Provider<void>((ref) {
  final onboarded = ref.watch(
    settingsProvider.select((settings) => settings.onboardingCompleted),
  );
  // Until then the location is only the default city.
  if (!onboarded) return;

  ref.listen(prayerWidgetPayloadProvider, (previous, next) {
    // No times calculated yet: keep what the widget has.
    if (previous == next ||
        (next.schedule.isEmpty &&
            !ref.read(prayerTimesProvider).noTimesToday)) {
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      ref.read(androidPrayerWidgetServiceProvider).sync(next);
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      ref.read(iosPrayerWidgetServiceProvider).sync(next);
    }
  }, fireImmediately: true);
});

/// Widget payload. Only changes when the schedule, the location or a setting
/// changes, so the native widget is written a few times a day. The native
/// widgets find the next prayer and run the live countdown themselves from
/// [PrayerWidgetPayload.schedule].
final prayerWidgetPayloadProvider = Provider.autoDispose<PrayerWidgetPayload>((
  ref,
) {
  final timesState = ref.watch(prayerTimesProvider);
  final location = ref.watch(locationProvider);
  final settings = ref.watch(settingsProvider);
  final now = ref.watch(clockProvider)();

  // Several days ahead (as far as notifications are scheduled), so the
  // widgets keep moving on when the app is not opened for a while instead
  // of freezing after tomorrow's Subuh.
  var yesterday = timesState.lateTimes;
  final laterDays = <Map<String, DateTime?>>[];
  final days = <PrayerWidgetDay>[];
  // The schedule in the widget ends where the sun stops rising or setting: the
  // next prayer it could count down to may be months away.
  var endsWithoutSun =
      timesState.noTimesToday || timesState.noTimesFromTomorrow;
  try {
    final timezoneName = PrayerTimezoneService.forLocation(location);
    Map<String, DateTime> timesOn(int day) =>
        PrayerCalculationService.calculatePrayerTimes(
          latitude: location.latitude,
          longitude: location.longitude,
          date: PrayerCalculationService.cityNoon(timezoneName, now, day),
          method: settings.calculationMethod,
          asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
          highLatitudeRule: HighLatitudeRuleKey.fromKey(
            settings.highLatitudeRule,
          ),
          timezoneName: timezoneName,
          offsets: settings.prayerOffsets,
        );
    for (var day = 0; day <= prayerNotificationHorizonDays; day++) {
      final start = PrayerCalculationService.cityDayStart(
        timezoneName,
        now,
        day,
      );
      days.add(
        PrayerWidgetDay(
          start: start,
          hijriLabel:
              hijriLabelOfDay(
                start,
                hijri: settings.hijri,
                isEnglish: settings.language == 'en',
              ) ??
              '',
        ),
      );
    }
    // The widget shows a late Isha among the five of its day.
    if (yesterday.isNotEmpty) yesterday = timesOn(-1);
    for (
      var day = 2;
      day < prayerNotificationHorizonDays && !endsWithoutSun;
      day++
    ) {
      laterDays.add(timesOn(day));
    }
  } on SunDoesNotRiseOrSet {
    endsWithoutSun = true;
  } catch (e) {
    debugPrint('Widget schedule beyond tomorrow unavailable: $e');
  }

  final slots = buildPrayerWidgetSlots(
    todayTimes: timesState.todayTimes,
    tomorrowTimes: timesState.tomorrowTimes,
    yesterdayTimes: yesterday,
    laterDays: laterDays,
    isEnglish: settings.language == 'en',
    uses24Hours: ref.watch(uses24HoursProvider),
  );
  final next = nextPrayerWidgetSlot(slots, now);
  return PrayerWidgetPayload(
    nextPrayerName: next?.name ?? '-',
    nextPrayerTimeLabel: next?.timeLabel ?? '--:--',
    // Fallback text for widgets that cannot run a live countdown.
    countdownLabel: next?.timeLabel ?? '--:--',
    locationLabel: location.label,
    hijriLabel: settings.language == 'en'
        ? "Today's prayer times"
        : 'Jadwal salat hari ini',
    schedule: encodePrayerWidgetSchedule(slots),
    days: encodePrayerWidgetDays(days),
    countdownFormat: settings.language == 'en' ? 'in %s' : '%s lagi',
    expiredLabel: endsWithoutSun
        ? AppLocalizations(Locale(settings.language)).noPrayerTimesTitle
        : settings.language == 'en'
        ? 'Open Solatify to update the times'
        : 'Buka Solatify untuk memperbarui jadwal',
  );
});

@immutable
class PrayerWidgetSlot {
  const PrayerWidgetSlot({
    required this.name,
    required this.time,
    required this.timeLabel,
    required this.day,
  });

  final String name;

  /// When the widget stops counting down to it. That is when the prayer
  /// begins, except beside a Fajr that begins before the Isha of the evening,
  /// see [buildPrayerWidgetSlots].
  final DateTime time;

  /// Clock time in the prayer location's timezone (not the device's), with AM
  /// or PM where the phone is set to 12 hours.
  final String timeLabel;

  /// The five from Fajr to Isha have the same number, also when Isha begins
  /// after midnight.
  final int day;
}

/// A calendar day in the prayer location, for the widget's Hijri date.
@immutable
class PrayerWidgetDay {
  const PrayerWidgetDay({required this.start, required this.hijriLabel});

  final DateTime start;
  final String hijriLabel;
}

const _slotKeys = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];

/// Today's and tomorrow's prayers, plus [laterDays], day by day from Fajr to
/// Isha. [yesterdayTimes] matter where one of them begins after midnight.
///
/// Like Home, the widget names Isha after Maghrib where both Isha and Fajr
/// begin in the middle of the night, also when Fajr is a few minutes earlier:
/// that Fajr then waits for Isha. An Isha well after Fajr is never next.
List<PrayerWidgetSlot> buildPrayerWidgetSlots({
  required Map<String, DateTime> todayTimes,
  required Map<String, DateTime> tomorrowTimes,
  Map<String, DateTime> yesterdayTimes = const {},
  List<Map<String, DateTime?>> laterDays = const [],
  bool isEnglish = false,
  required bool uses24Hours,
}) {
  final l = AppLocalizations(Locale(isEnglish ? 'en' : 'id'));
  final days = <Map<String, DateTime?>>[
    yesterdayTimes,
    todayTimes,
    tomorrowTimes,
    ...laterDays,
  ];
  final slots = <PrayerWidgetSlot>[];
  DateTime? previous;
  for (final (day, times) in days.indexed) {
    final nextFajr = day + 1 < days.length ? days[day + 1]['subuh'] : null;
    for (final key in _slotKeys) {
      final time = times[key];
      if (time == null) continue;
      final DateTime until;
      if (nextFajr != null &&
          time.isAfter(nextFajr) &&
          !(key == 'isya' && ishaComesNext((isha: time, fajr: nextFajr)))) {
        until = nextFajr.add(const Duration(milliseconds: 1));
      } else {
        until = previous != null && time.isBefore(previous) ? previous : time;
        previous = until;
      }
      slots.add(
        PrayerWidgetSlot(
          // Same names as the app, so Friday's Dhuhr reads Jumu'ah too.
          name: l.prayerNameOn(key, time),
          time: until,
          timeLabel: formatClockTime(time, uses24Hours: uses24Hours),
          day: day,
        ),
      );
    }
  }
  return slots;
}

/// The first prayer after [now]. After Isya this is tomorrow's Subuh, not
/// today's (which has already passed).
PrayerWidgetSlot? nextPrayerWidgetSlot(
  List<PrayerWidgetSlot> slots,
  DateTime now,
) {
  PrayerWidgetSlot? next;
  for (final slot in slots) {
    if (slot.time.isAfter(now) &&
        (next == null || slot.time.isBefore(next.time))) {
      next = slot;
    }
  }
  return next;
}

String encodePrayerWidgetDays(List<PrayerWidgetDay> days) => days
    .map((day) => '${day.start.millisecondsSinceEpoch}|${day.hijriLabel}')
    .join(';');

/// With an empty entry between one day of prayer and the next.
String encodePrayerWidgetSchedule(List<PrayerWidgetSlot> slots) {
  final entries = <String>[];
  for (final (index, slot) in slots.indexed) {
    if (index > 0 && slots[index - 1].day != slot.day) entries.add('');
    entries.add(
      '${slot.name}|${slot.time.millisecondsSinceEpoch}|${slot.timeLabel}',
    );
  }
  return entries.join(';');
}
