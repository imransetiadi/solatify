class PrayerTimesStateEntity {
  const PrayerTimesStateEntity({
    required this.todayTimes,
    required this.tomorrowTimes,
    this.lateIsha,
  });

  final Map<String, DateTime> todayTimes;
  final Map<String, DateTime> tomorrowTimes;

  /// The Isha of yesterday when it begins after midnight, as in the summer of
  /// northern Europe. It is in neither [todayTimes] nor [tomorrowTimes], but
  /// until it begins it is the next prayer.
  final DateTime? lateIsha;

  PrayerTimesStateEntity copyWith({
    Map<String, DateTime>? todayTimes,
    Map<String, DateTime>? tomorrowTimes,
    DateTime? lateIsha,
  }) {
    return PrayerTimesStateEntity(
      todayTimes: todayTimes ?? this.todayTimes,
      tomorrowTimes: tomorrowTimes ?? this.tomorrowTimes,
      lateIsha: lateIsha ?? this.lateIsha,
    );
  }
}
