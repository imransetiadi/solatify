/// When the last third of the night starts, the night running from
/// [maghrib] to [nextFajr]. Rounded up to the minute, so the minute shown
/// lies inside the last third. Null when the two do not enclose a night,
/// which happens where the sun does not set.
DateTime? lastThirdOfNight({
  required DateTime maghrib,
  required DateTime nextFajr,
}) {
  final night = nextFajr.difference(maghrib);
  if (night <= Duration.zero || night >= const Duration(days: 1)) return null;
  final start = maghrib.add(night * 2 ~/ 3);
  final past = start.millisecondsSinceEpoch % Duration.millisecondsPerMinute;
  return past == 0
      ? start
      : start.add(
          Duration(milliseconds: Duration.millisecondsPerMinute - past),
        );
}
