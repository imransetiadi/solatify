import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_question_provider.dart';
import 'package:solatify/features/hijri_calendar/presentation/widgets/hijri_question_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/asr_question_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/method_choices_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/asr_question_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/high_latitude_rule_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_choice_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_suggestion_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// What the app has to ask about the times of [day] and the Hijri dates, one
/// question at a time, on Home and on the schedule page. Takes no room when there is nothing.
class ScheduleQuestionCard extends ConsumerWidget {
  const ScheduleQuestionCard({
    super.key,
    required this.day,
    this.margin = EdgeInsets.zero,
  });

  final DateTime day;

  /// Around the card, and not there when the card is not.
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The method goes first: it moves the times that the others are about.
    final choices = ref.watch(methodChoicesProvider(day));
    if (choices != null) {
      return Padding(
        padding: margin,
        child: MethodChoiceCard(choices: choices),
      );
    }
    final country = ref.watch(
      locationProvider.select((place) => place.country),
    );
    final method = MethodSuggestionCard.pendingFor(
      ref.watch(settingsProvider),
      country,
    );
    if (method != null) {
      return Padding(
        padding: margin,
        child: MethodSuggestionCard(country: country, method: method),
      );
    }
    final asr = ref.watch(asrQuestionProvider(day));
    if (asr != null) {
      return Padding(
        padding: margin,
        child: AsrQuestionCard(times: asr),
      );
    }
    final hijri = ref.watch(hijriQuestionProvider).valueOrNull;
    if (hijri != null) {
      return Padding(
        padding: margin,
        child: HijriQuestionCard(question: hijri),
      );
    }
    return HighLatitudeRuleCard(day: day, margin: margin);
  }
}
