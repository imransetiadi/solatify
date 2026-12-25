import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/hijri_calendar/domain/services/official_calendar.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_calendar_provider.dart';
import 'package:solatify/features/home/presentation/providers/ramadan_moment_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The official calendar of the country where the user lives, as long as they
/// have not said which one they follow: neither chosen a calendar nor moved its
/// dates. The app goes on with its own until then.
final undecidedOfficialMonthsProvider = Provider<HijriMonths?>((ref) {
  final isDecided = ref.watch(
    settingsProvider.select(
      (settings) =>
          settings.hijriMonthsChosen || settings.hijriDayAdjustment != 0,
    ),
  );
  if (isDecided) return null;
  final country = ref.watch(
    locationProvider.select((place) => place.isAssumed ? '' : place.country),
  );
  return officialHijriMonths(country);
});

/// The official calendar to ask about, with the days of worship that make it
/// matter now.
typedef HijriQuestion = ({HijriMonths official, List<DayOnTwoDates> days});

/// Null while there is nothing to ask, and while Home asks whether Ramadan goes
/// on: where the user lives that is decided by then, whatever the calendars say.
final hijriQuestionProvider = FutureProvider.autoDispose<HijriQuestion?>((
  ref,
) async {
  final official = ref.watch(undecidedOfficialMonthsProvider);
  if (official == null) return null;
  final asksForRamadanEnd = ref.watch(
    ramadanEndProvider.select((end) => end != null && end.length == null),
  );
  if (asksForRamadanEnd) return null;
  final today = ref.watch(todayProvider);
  final getHijriEvents = ref.watch(getHijriEventsUseCaseProvider);
  final hijri = ref.watch(settingsProvider.select((s) => s.hijri));
  final days = worshipOnTwoDates(
    own: await getHijriEvents.execute(today: today, hijri: hijri),
    official: await getHijriEvents.execute(
      today: today,
      hijri: HijriCorrection(
        months: official,
        ramadanLengths: hijri.ramadanLengths,
      ),
    ),
    today: today,
  );
  return days.isEmpty ? null : (official: official, days: days);
});
