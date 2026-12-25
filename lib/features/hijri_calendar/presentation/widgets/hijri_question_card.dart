import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_question_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/times_choice_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Asks which Hijri calendar the user follows, with the dates that a day of
/// worship has in each. It takes no side, and either answer hides it for good.
class HijriQuestionCard extends ConsumerStatefulWidget {
  const HijriQuestionCard({super.key, required this.question});

  final HijriQuestion question;

  @override
  ConsumerState<HijriQuestionCard> createState() => _HijriQuestionCardState();
}

class _HijriQuestionCardState extends ConsumerState<HijriQuestionCard> {
  /// The card comes up where the one before it was answered, so the second tap
  /// of a double tap would answer it unread.
  late final Timer _settling;

  @override
  void initState() {
    super.initState();
    _settling = Timer(const Duration(milliseconds: 500), () {});
  }

  @override
  void dispose() {
    _settling.cancel();
    super.dispose();
  }

  void _answer(HijriMonths months) {
    if (_settling.isActive) return;
    SolatifyHaptics.selection();
    ref.read(settingsProvider.notifier).updateHijriMonths(months);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (:official, :days) = widget.question;
    final inUse = ref.watch(settingsProvider.select((s) => s.hijriMonths));
    final date = DateFormat('EEEE, d MMMM', l.isEnglish ? 'en_US' : 'id_ID');
    // "Hari Arafah (9 Dzulhijjah)": the date in brackets is the same in both.
    String line(HijriEvent event) =>
        '${l.tr(event.nameId).split(' (').first}: '
        '${date.format(event.gregorianDate)}';

    return TimesChoiceCard(
      title: l.hijriQuestionTitle,
      note: l.hijriQuestionNote,
      choices: [
        TimesChoice(
          label: l.hijriMonthsLabel(official),
          times: [for (final day in days) line(day.official)].join('\n'),
          onTap: () => _answer(official),
        ),
        TimesChoice(
          label: l.hijriCalendarInUse(inUse),
          times: [for (final day in days) line(day.own)].join('\n'),
          onTap: () => _answer(inUse),
        ),
      ],
    );
  }
}
