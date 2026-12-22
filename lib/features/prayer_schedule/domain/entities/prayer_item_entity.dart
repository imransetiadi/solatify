class PrayerItemEntity {
  const PrayerItemEntity({
    required this.name,
    required this.time,
    required this.key,
  });

  final String name;

  /// Null when it cannot be calculated: Asr where the sun is too low.
  final DateTime? time;
  final String key;
}
