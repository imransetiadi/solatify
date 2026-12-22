import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/hijri_calendar/data/repositories/hijri_calendar_repository_impl.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/domain/repositories/hijri_calendar_repository.dart';
import 'package:solatify/features/hijri_calendar/domain/usecases/get_hijri_events.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

// Data Source Provider
final hijriCalendarLocalDataSourceProvider =
    Provider<HijriCalendarLocalDataSource>((ref) {
      return const HijriCalendarLocalDataSourceImpl();
    });

// Repository Provider
final hijriCalendarRepositoryProvider = Provider<HijriCalendarRepository>((
  ref,
) {
  final localDataSource = ref.watch(hijriCalendarLocalDataSourceProvider);
  return HijriCalendarRepositoryImpl(localDataSource: localDataSource);
});

// UseCase Provider
final getHijriEventsUseCaseProvider = Provider<GetHijriEvents>((ref) {
  final repository = ref.watch(hijriCalendarRepositoryProvider);
  return GetHijriEvents(repository);
});

// Presentation State Provider (Asynchronously fetch Events).
// Built around today, so it is asked again on a new day.
final hijriEventsProvider = FutureProvider.autoDispose<List<HijriEvent>>((
  ref,
) async {
  final today = ref.watch(todayProvider);
  final getHijriEvents = ref.watch(getHijriEventsUseCaseProvider);
  final adjustment = ref.watch(
    settingsProvider.select((s) => s.hijriDayAdjustment),
  );
  return getHijriEvents.execute(today: today, dayAdjustment: adjustment);
});

// Derived Provider for upcoming events (today's events included).
final upcomingHijriEventsProvider =
    FutureProvider.autoDispose<List<HijriEvent>>((ref) async {
      final today = ref.watch(todayProvider);
      final events = await ref.watch(hijriEventsProvider.future);
      return upcomingHijriEvents(events, today);
    });

/// How long before its day Home announces an event.
const int homeEventDaysAhead = 3;

/// The next day to get ready for, from [homeEventDaysAhead] days before until
/// the day itself. Null on most days of the year.
final homeHijriEventProvider = Provider.autoDispose<HijriEvent?>((ref) {
  final today = ref.watch(todayProvider);
  final upcoming = ref.watch(upcomingHijriEventsProvider).valueOrNull;
  for (final event in upcoming ?? const <HijriEvent>[]) {
    if (calendarDaysBetween(today, event.gregorianDate) > homeEventDaysAhead) {
      return null;
    }
    if (event.hasWorship) return event;
  }
  return null;
});

/// Events on or after [now]'s calendar day, soonest first. Compared by date
/// only, so an event stays listed for its whole day instead of disappearing
/// at 00:00.
List<HijriEvent> upcomingHijriEvents(List<HijriEvent> events, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  return events.where((event) {
    final date = event.gregorianDate;
    return !DateTime(date.year, date.month, date.day).isBefore(today);
  }).toList()..sort((a, b) => a.gregorianDate.compareTo(b.gregorianDate));
}
