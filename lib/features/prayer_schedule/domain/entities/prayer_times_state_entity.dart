class PrayerTimesStateEntity {
  const PrayerTimesStateEntity({
    required this.todayTimes,
    required this.tomorrowTimes,
    this.lateIsha,
    this.noTimesToday = false,
  });

  /// By prayer key. Near the poles 'ashar' can be missing, see
  /// [noTimesToday] for the days without any.
  final Map<String, DateTime> todayTimes;
  final Map<String, DateTime> tomorrowTimes;

  /// The Isha of yesterday when it begins after midnight, as in the summer of
  /// northern Europe. It is in neither [todayTimes] nor [tomorrowTimes], but
  /// until it begins it is the next prayer.
  final DateTime? lateIsha;

  /// The sun does not rise or does not set at the place today, so there is
  /// nothing to work the times out from. Tells an empty [todayTimes] apart
  /// from one that is still to be calculated.
  final bool noTimesToday;

  /// Today is the last day with times before the sun stops rising or setting.
  bool get noTimesFromTomorrow =>
      todayTimes.isNotEmpty && tomorrowTimes.isEmpty;

  PrayerTimesStateEntity copyWith({
    Map<String, DateTime>? todayTimes,
    Map<String, DateTime>? tomorrowTimes,
    DateTime? lateIsha,
    bool? noTimesToday,
  }) {
    return PrayerTimesStateEntity(
      todayTimes: todayTimes ?? this.todayTimes,
      tomorrowTimes: tomorrowTimes ?? this.tomorrowTimes,
      lateIsha: lateIsha ?? this.lateIsha,
      noTimesToday: noTimesToday ?? this.noTimesToday,
    );
  }
}
