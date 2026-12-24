import 'package:solatify/features/tracker/domain/services/day_key.dart';

/// Days of menstruation or postnatal bleeding, on which the tracker expects
/// no prayers. They are the user's own marks: the app never says how many
/// days there can be or when to pray again.
class ExcusedDays {
  const ExcusedDays({
    this.enabled = false,
    this.days = const {},
    this.markedUntil,
  });

  factory ExcusedDays.fromJson(Object? json) {
    if (json is! Map) return const ExcusedDays();
    final days = json['days'];
    final markedUntil = json['markedUntil'];
    return ExcusedDays(
      enabled: json['enabled'] == true,
      days: {
        if (days is List)
          for (final day in days.whereType<String>())
            if (DateTime.tryParse(day) != null) day,
      },
      markedUntil: markedUntil is String
          ? DateTime.tryParse(markedUntil)
          : null,
    );
  }

  /// Whether the tracker offers to mark days; chosen in Settings.
  final bool enabled;

  /// By date, see [dayKey].
  final Set<String> days;

  /// While a period is going on, the last day marked so far: every new day
  /// is marked too, until the user says it is over. Null otherwise.
  final DateTime? markedUntil;

  bool get isOngoing => markedUntil != null;

  bool contains(DateTime date) => days.contains(dayKey(date));

  /// Also a day still to come while a period is going on: it is marked when it
  /// comes.
  bool covers(DateTime date) {
    final last = markedUntil;
    return contains(date) ||
        // Keys sort by date.
        (last != null && dayKey(date).compareTo(dayKey(last)) > 0);
  }

  /// Marks the days that went by since the app was last used.
  ExcusedDays caughtUp(DateTime today) {
    final last = markedUntil;
    if (last == null || !_dateOnly(today).isAfter(last)) return this;
    return _mark(from: _next(last), today: today);
  }

  /// Marks [date] and, when it is [ongoing], every day after it.
  ExcusedDays start(
    DateTime date, {
    required bool ongoing,
    required DateTime today,
  }) => ongoing
      ? _mark(from: date, today: today)
      : ExcusedDays(
          enabled: enabled,
          days: {...days, dayKey(date)},
          markedUntil: markedUntil,
        );

  /// Whether every day from [date] on belongs to the period going on.
  bool isPartOfOngoing(DateTime date) {
    final last = markedUntil;
    if (last == null || _dateOnly(date).isAfter(last)) return false;
    for (var day = _dateOnly(date); !day.isAfter(last); day = _next(day)) {
      if (!contains(day)) return false;
    }
    return true;
  }

  /// First day of the unbroken row of marked days that [date] is in.
  DateTime firstDayOf(DateTime date) {
    var first = _dateOnly(date);
    while (contains(_previous(first))) {
      first = _previous(first);
    }
    return first;
  }

  /// Makes [date] the last day of the period that is going on.
  ExcusedDays finishOn(DateTime date) {
    final last = dayKey(date);
    return ExcusedDays(
      enabled: enabled,
      // Keys sort by date.
      days: {
        for (final day in days)
          if (day.compareTo(last) <= 0) day,
      },
    );
  }

  /// Takes the mark off [date]. On the newest day of a period this also
  /// ends it: tomorrow should not be marked again.
  ExcusedDays without(DateTime date) => ExcusedDays(
    enabled: enabled,
    days: {...days}..remove(dayKey(date)),
    markedUntil: markedUntil != null && dayKey(markedUntil!) == dayKey(date)
        ? null
        : markedUntil,
  );

  /// Turning it off also ends a period that is going on; past days stay, so
  /// the streak does not change.
  ExcusedDays withEnabled(bool value) => ExcusedDays(
    enabled: value,
    days: days,
    markedUntil: value ? markedUntil : null,
  );

  ExcusedDays _mark({required DateTime from, required DateTime today}) {
    final end = _dateOnly(today);
    final marked = {...days};
    for (var day = _dateOnly(from); !day.isAfter(end); day = _next(day)) {
      marked.add(dayKey(day));
    }
    return ExcusedDays(enabled: enabled, days: marked, markedUntil: end);
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'days': days.toList()..sort(),
    if (markedUntil != null) 'markedUntil': dayKey(markedUntil!),
  };

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  // Not 24 hours: days are longer or shorter when the clocks change.
  static DateTime _next(DateTime day) =>
      DateTime(day.year, day.month, day.day + 1);
  static DateTime _previous(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);
}
