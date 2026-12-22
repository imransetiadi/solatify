/// A moment on the date that a day's [times] belong to: Dhuhr, never far from
/// noon. Fajr can begin before midnight, on the evening before (Vorkuta,
/// Kirov), and Maghrib and Isha after it. Null when there are no times.
DateTime? scheduleDate(Map<String, DateTime?> times) => times['dzuhur'];
