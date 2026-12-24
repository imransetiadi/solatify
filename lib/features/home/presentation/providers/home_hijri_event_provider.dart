import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_calendar_provider.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';

/// How long before its day Home announces an event.
const int homeEventDaysAhead = 3;

/// The next day to get ready for, from [homeEventDaysAhead] days before until
/// the day itself. Null on most days of the year.
///
/// Maghrib ends a day. From then on the event of tomorrow is shown, if there
/// is one: Eid al-Adha on the evening of Arafah. Without one, that of today
/// stays: the last ten nights of Ramadan have only begun.
final homeHijriEventProvider = Provider.autoDispose<HijriEvent?>((ref) {
  final today = ref.watch(todayProvider);
  final upcoming = ref.watch(upcomingHijriEventsProvider).valueOrNull;
  int daysTo(HijriEvent event) =>
      calendarDaysBetween(today, event.gregorianDate);
  final events = [
    for (final event in upcoming ?? const <HijriEvent>[])
      if (event.hasWorship && daysTo(event) <= homeEventDaysAhead) event,
  ];
  if (events.isEmpty || daysTo(events.first) > 0) return events.firstOrNull;

  // Asked again when a prayer begins.
  ref.watch(countdownProvider.select((state) => state.nextPrayerKey));
  final maghrib = ref.watch(prayerTimesProvider).todayTimes['magrib'];
  final isOver =
      maghrib != null && !ref.watch(clockProvider)().isBefore(maghrib);
  return isOver
      ? events.firstWhere(
          (event) => daysTo(event) == 1,
          orElse: () => events.first,
        )
      : events.first;
});
