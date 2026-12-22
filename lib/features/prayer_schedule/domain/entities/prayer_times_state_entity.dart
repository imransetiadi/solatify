class PrayerTimesStateEntity {
  const PrayerTimesStateEntity({
    required this.todayTimes,
    required this.tomorrowTimes,
  });

  final Map<String, DateTime> todayTimes;
  final Map<String, DateTime> tomorrowTimes;

  PrayerTimesStateEntity copyWith({
    Map<String, DateTime>? todayTimes,
    Map<String, DateTime>? tomorrowTimes,
  }) {
    return PrayerTimesStateEntity(
      todayTimes: todayTimes ?? this.todayTimes,
      tomorrowTimes: tomorrowTimes ?? this.tomorrowTimes,
    );
  }
}
