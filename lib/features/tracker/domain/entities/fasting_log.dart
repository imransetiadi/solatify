enum MissedFastReason {
  illness,
  travel,
  menstruation,
  other;

  static MissedFastReason? fromName(Object? name) {
    for (final reason in values) {
      if (reason.name == name) return reason;
    }
    return null;
  }
}

/// One Ramadan day: fasted or not, and, only if the user wants, why not.
class FastDay {
  const FastDay({required this.fasted, this.reason});

  final bool fasted;
  final MissedFastReason? reason;
}

/// The Ramadan days someone has logged, and how many fasts they still have
/// to make up. The number is theirs to set: the app adds and removes the
/// days marked as not fasted, and never decides whether one has to be made
/// up.
class FastingLog {
  const FastingLog({this.days = const {}, this.owed = 0});

  factory FastingLog.fromJson(Object? json) {
    if (json is! Map) return const FastingLog();
    final days = <String, FastDay>{};
    if (json['days'] case final Map<dynamic, dynamic> stored) {
      for (final MapEntry(:key, :value) in stored.entries) {
        if (key is! String || value is! Map) continue;
        final fasted = value['fasted'];
        if (fasted is! bool) continue;
        days[key] = FastDay(
          fasted: fasted,
          reason: fasted ? null : MissedFastReason.fromName(value['reason']),
        );
      }
    }
    final owed = json['owed'];
    return FastingLog(
      days: days,
      owed: owed is int ? owed.clamp(0, maxOwed) : 0,
    );
  }

  /// More than a lifetime of Ramadans; only keeps typing errors in check.
  static const int maxOwed = 3000;

  /// By date in the city, `yyyy-MM-dd`.
  final Map<String, FastDay> days;
  final int owed;

  static String keyOf(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  FastDay? dayAt(DateTime date) => days[keyOf(date)];

  /// Logs [date], or clears it when [day] is null, and moves [owed] along
  /// when the day becomes or stops being one that was not fasted.
  FastingLog withDay(DateTime date, FastDay? day) {
    final key = keyOf(date);
    final wasMissed = days[key]?.fasted == false;
    final isMissed = day?.fasted == false;
    final updated = Map<String, FastDay>.of(days)..remove(key);
    if (day != null) updated[key] = day;
    return FastingLog(
      days: updated,
      owed: (owed + (isMissed ? 1 : 0) - (wasMissed ? 1 : 0)).clamp(0, maxOwed),
    );
  }

  FastingLog withOwed(int value) =>
      FastingLog(days: days, owed: value.clamp(0, maxOwed));

  Map<String, dynamic> toJson() => {
    'owed': owed,
    'days': {
      for (final MapEntry(:key, :value) in days.entries)
        key: {
          'fasted': value.fasted,
          if (value.reason != null) 'reason': value.reason!.name,
        },
    },
  };
}
