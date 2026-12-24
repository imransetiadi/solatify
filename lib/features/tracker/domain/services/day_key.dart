/// [date] as `yyyy-MM-dd`, the way tracker data is stored by day.
String dayKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// The day that [key] stands for, null when it is not one of [dayKey].
DateTime? dayOfKey(String key) {
  final day = RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(key)
      ? DateTime.tryParse(key)
      : null;
  return day == null || dayKey(day) != key ? null : day;
}
