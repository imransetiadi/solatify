import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';

/// [part], which must have something left to read, as a text for [today]:
/// "Today: juz 5", or "Juz 5, until Thursday" when it has several days. From a
/// week on a weekday could be the wrong one: "Juz 5, until 14 January".
String khatamPartText(AppLocalizations l, KhatamPart part, DateTime today) {
  final juz = juzListText(part.juz);
  final days = calendarDaysBetween(today, part.dueBy);
  return days == 0
      ? l.khatamToday(juz)
      : l.khatamPartUntil(
          juz,
          DateFormat(
            days < 7 ? 'EEEE' : 'd MMMM',
            l.isEnglish ? 'en_US' : 'id_ID',
          ).format(part.dueBy),
        );
}
