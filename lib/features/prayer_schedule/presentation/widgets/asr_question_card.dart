import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/times_choice_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Asks when Asr begins at the user's mosque, with the time of each school. It
/// takes no side, and either answer hides it everywhere it is shown.
class AsrQuestionCard extends ConsumerStatefulWidget {
  const AsrQuestionCard({super.key, required this.times});

  final Map<AsrMadhab, DateTime> times;

  @override
  ConsumerState<AsrQuestionCard> createState() => _AsrQuestionCardState();
}

class _AsrQuestionCardState extends ConsumerState<AsrQuestionCard> {
  /// The card comes up where "Use it" of the offer of a method was, so the
  /// second tap of a double tap would answer it unread.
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

  void _answer(AsrMadhab school) {
    if (_settling.isActive) return;
    SolatifyHaptics.selection();
    ref.read(settingsProvider.notifier).updateAsrMadhab(school.name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TimesChoiceCard(
      title: l.asrQuestionTitle,
      note: l.asrQuestionNote,
      choices: [
        for (final MapEntry(key: school, value: asr) in widget.times.entries)
          TimesChoice(
            label: '${l.prayerName('ashar')} ${context.clockTime(asr)}',
            times: l.asrMadhabLabel(school.name),
            onTap: () => _answer(school),
          ),
      ],
    );
  }
}
