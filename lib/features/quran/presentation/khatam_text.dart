import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';

/// [part], which must have something left to read, as a text for [today]:
/// "Today: juz 5", or "Juz 5, until Thursday" when it has several days.
String khatamPartText(AppLocalizations l, KhatamPart part, DateTime today) {
  final juz = juzListText(part.juz);
  return calendarDaysBetween(today, part.dueBy) == 0
      ? l.khatamToday(juz)
      : l.khatamPartUntil(
          juz,
          DateFormat(
            'EEEE',
            l.isEnglish ? 'en_US' : 'id_ID',
          ).format(part.dueBy),
        );
}
