/// The earliest prayer time from which each prayer may have been performed
/// today. Ashar and Isya open with the prayer before them, because a
/// traveller may combine them early (jamak taqdim).
const _opensWith = {'ashar': 'dzuhur', 'isya': 'magrib'};

/// When [prayerKey] can first be checked off on [logDate], or null when there
/// is nothing to wait for: a past date, or a schedule for another day.
DateTime? prayerOpensAt({
  required String prayerKey,
  required DateTime logDate,
  required Map<String, DateTime> todayTimes,
  required DateTime now,
}) {
  final opens = todayTimes[_opensWith[prayerKey] ?? prayerKey];
  if (opens == null ||
      opens.year != logDate.year ||
      opens.month != logDate.month ||
      opens.day != logDate.day ||
      !now.isBefore(opens)) {
    return null;
  }
  return opens;
}
