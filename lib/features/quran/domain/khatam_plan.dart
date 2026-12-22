import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/quran/domain/juz.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';

/// What to read now, so that the rest fits in the days that are left.
class KhatamPart {
  const KhatamPart({required this.juz, required this.dueBy});

  /// Still to read, in order. Empty when today's part is done.
  final List<int> juz;

  /// The day to finish [juz] by: today, or later when there are more days
  /// than juz left.
  final DateTime dueBy;
}

/// A target to finish the 30 juz of the Qur'an by a day of one's choice.
///
/// Nobody is ever behind: what is left is spread evenly over the days that
/// are left, see [partOn].
class KhatamPlan {
  const KhatamPlan({required this.lastDay, this.finished = const {}});

  final DateTime lastDay;

  /// The juz that were ticked off, with the day that happened.
  final Map<int, DateTime> finished;

  static final int totalJuz = juzStarts.length;

  bool get isComplete => finished.length >= totalJuz;
  int get juzLeft => totalJuz - finished.length;

  List<int> get _open => [
    for (var juz = 1; juz <= totalJuz; juz++)
      if (!finished.containsKey(juz)) juz,
  ];

  /// The part for [today], or null when there is nothing left to read or
  /// the last day has passed.
  ///
  /// It is worked out from what was left this morning, so ticking a juz
  /// today does not bring up another one for today.
  KhatamPart? partOn(DateTime today) {
    final daysLeft = calendarDaysBetween(today, lastDay) + 1;
    if (isComplete || daysLeft < 1) return null;

    final doneToday = finished.values
        .where((day) => calendarDaysBetween(today, day) >= 0)
        .length;
    final leftThisMorning = juzLeft + doneToday;
    if (leftThisMorning >= daysLeft) {
      final perDay = (leftThisMorning / daysLeft).ceil();
      return KhatamPart(
        juz: _open.take((perDay - doneToday).clamp(0, totalJuz)).toList(),
        dueBy: today,
      );
    }
    return KhatamPart(
      juz: doneToday > 0 ? const [] : [_open.first],
      dueBy: addCalendarDays(today, daysLeft ~/ leftThisMorning - 1),
    );
  }

  /// Ticks [juz] off on [today], or takes the tick away.
  KhatamPlan toggle(int juz, DateTime today) {
    final next = {...finished};
    if (next.remove(juz) == null) next[juz] = today;
    return KhatamPlan(lastDay: lastDay, finished: next);
  }

  Map<String, Object> toMap() => {
    'lastDay': dayKey(lastDay),
    'finished': {
      for (final MapEntry(key: juz, value: day) in finished.entries)
        '$juz': dayKey(day),
    },
  };

  /// Null when [stored] is not a plan; entries that make no sense are left
  /// out.
  static KhatamPlan? fromMap(Object? stored) {
    if (stored is! Map) return null;
    final lastDay = DateTime.tryParse('${stored['lastDay']}');
    if (lastDay == null) return null;
    final finished = stored['finished'];
    return KhatamPlan(
      lastDay: lastDay,
      finished: {
        if (finished is Map)
          for (final entry in finished.entries)
            if ((
                  int.tryParse('${entry.key}'),
                  DateTime.tryParse('${entry.value}'),
                )
                case (final juz?, final day?) when juz >= 1 && juz <= totalJuz)
              juz: day,
      },
    );
  }
}

/// Consecutive juz as a range: "4", "4, 5", "4–7", "4–7, 9".
String juzListText(List<int> juz) {
  final parts = <String>[];
  for (var i = 0; i < juz.length;) {
    var last = i;
    while (last + 1 < juz.length && juz[last + 1] == juz[last] + 1) {
      last++;
    }
    parts.add(
      last - i >= 2
          ? '${juz[i]}–${juz[last]}'
          : juz.sublist(i, last + 1).join(', '),
    );
    i = last + 1;
  }
  return parts.join(', ');
}
