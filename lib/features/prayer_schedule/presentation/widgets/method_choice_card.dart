import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/prayer_schedule/domain/services/country_of.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/method_choices_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/times_choice_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Where the mosques of a country follow different timetables: the methods to
/// choose from, with the Fajr and the Isha of a day. It takes no side and
/// changes nothing by itself; any answer hides it everywhere it is shown.
class MethodChoiceCard extends ConsumerWidget {
  const MethodChoiceCard({super.key, required this.choices});

  final Map<String, FajrAndIsha> choices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    final country = ref.watch(
      locationProvider.select((place) => countryOf(place.country)),
    );
    final current = ref.watch(
      settingsProvider.select((s) => s.calculationMethod),
    );
    return TimesChoiceCard(
      title: l.methodChoiceTitle(country),
      note: l.methodChoiceNote,
      choices: [
        for (final MapEntry(key: method, value: times) in choices.entries)
          TimesChoice(
            label: calculationMethodLabels[method] ?? method,
            times:
                '${l.prayerName('subuh')} ${context.clockTime(times.fajr)}, '
                '${l.prayerName('isya')} ${context.clockTime(times.isha)}',
            note: method == 'MoonsightingCommittee'
                ? l.nearLondonTimetable
                : null,
            onTap: () {
              SolatifyHaptics.selection();
              notifier.updateCalculationMethod(method);
            },
          ),
        TimesChoice(
          label: l.keepMethod(calculationMethodLabels[current] ?? current),
          onTap: () {
            SolatifyHaptics.selection();
            notifier.dismissMethodSuggestion();
          },
        ),
      ],
    );
  }
}
