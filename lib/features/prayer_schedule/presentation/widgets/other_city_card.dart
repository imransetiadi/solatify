import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/core/widgets/action_message.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/domain/services/country_of.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_city_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The prayer times of another city below those of the own one, or an offer to
/// choose such a city.
class OtherCityCard extends ConsumerWidget {
  const OtherCityCard({super.key, required this.day, required this.ownDay});

  /// The day that was picked, or null for the day it is in that city now.
  final DateTime? day;

  /// The day that the times of the own city are of.
  final DateTime ownDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(otherCityProvider);
    final times = ref.watch(otherCityDayProvider(day));
    if (place == null || times == null) return const _Offer();

    final l = AppLocalizations.of(context);
    final muted = SolatifyColors.muted(context);
    final note = TextStyle(
      color: muted,
      fontSize: SolatifyType.caption,
      height: 1.4,
    );
    final isOtherDate = calendarDaysBetween(ownDay, times.date) != 0;
    final showsToday = day == null;
    final hasCorrections = ref.watch(
      settingsProvider.select(
        (settings) =>
            settings.prayerOffsets.values.any((minutes) => minutes != 0),
      ),
    );
    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: MergeSemantics(
                  child: Semantics(
                    header: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.otherCity, style: note),
                        Text(
                          place.label,
                          style: TextStyle(
                            color: SolatifyColors.text(context),
                            fontSize: SolatifyType.cardTitle,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: l.changeOtherCity(place.city),
                icon: const Icon(Icons.edit_location_alt_outlined),
                iconSize: SolatifyIconSize.cardIcon,
                color: SolatifyColors.accent(context),
                onPressed: () {
                  SolatifyHaptics.selection();
                  showOtherCityDialog(context);
                },
              ),
              IconButton(
                tooltip: l.removeOtherCity(place.city),
                icon: const Icon(Icons.close_rounded),
                iconSize: SolatifyIconSize.cardIcon,
                color: muted,
                onPressed: () => _remove(context, ref, place),
              ),
            ],
          ),
          if (showsToday) ...[
            const SizedBox(height: SolatifySpacing.xs),
            Text(
              l.timeThere(
                context.clockTime(times.now),
                date: isOtherDate
                    ? DateFormat(
                        'EEEE, d MMMM',
                        l.isEnglish ? 'en_US' : 'id_ID',
                      ).format(times.date)
                    : null,
              ),
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.body,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: SolatifySpacing.sm),
          if (times.times.isEmpty)
            Text(
              l.otherCityWithoutTimes(place.city),
              style: note.copyWith(fontSize: SolatifyType.body),
            )
          else ...[
            for (final key in prayerOffsetKeys)
              _TimeRow(
                name: l.prayerNameOn(key, times.date),
                time: times.times[key],
                isNext: showsToday && key == times.nextKey,
              ),
            const SizedBox(height: SolatifySpacing.sm),
            Text(
              [
                _reason(l, place, times),
                if (times.hanafiAsr case final asr?)
                  l.hanafiAsrThere(context.clockTime(asr)),
                if (hasCorrections) l.otherCityWithoutCorrections,
                if (times.dependsOnRule) l.otherCityShortNight,
                l.adhanFollows(ref.watch(locationProvider).city),
              ].join(' '),
              style: note,
            ),
          ],
        ],
      ),
    );
  }

  /// Which method the times follow, and why that one.
  String _reason(AppLocalizations l, LocationEntity place, OtherCityDay times) {
    final method = calculationMethodLabels[times.method] ?? times.method;
    final country = countryOf(place.country);
    if (suggestsOwnTimetable(place.country)) {
      return l.otherCityOfficialMethod(method, country);
    }
    return switch (timetableBehindSuggestion(place.country)) {
      final timetable? => l.otherCityClosestMethod(method, timetable),
      null => l.otherCityMethod(
        method,
        commonIn: times.isMethodOfCountry ? country : null,
      ),
    };
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    LocationEntity place,
  ) async {
    SolatifyHaptics.selection();
    final cities = ref.read(otherCityProvider.notifier);
    if (!await cities.remove() || !context.mounted) return;
    final l = AppLocalizations.of(context);
    showActionMessage(
      context,
      message: l.otherCityRemoved(place.city),
      actionLabel: l.undo,
      onAction: () => cities.show(place),
    );
  }
}

class _Offer extends ConsumerWidget {
  const _Offer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final muted = SolatifyColors.muted(context);
    final city = ref.watch(locationProvider.select((place) => place.city));
    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      onTap: () {
        SolatifyHaptics.selection();
        showOtherCityDialog(context);
      },
      child: Row(
        children: [
          Icon(
            Icons.travel_explore_rounded,
            color: SolatifyColors.accent(context),
            size: SolatifyIconSize.heroIcon,
          ),
          const SizedBox(width: SolatifySpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.seeOtherCity,
                  style: TextStyle(
                    color: SolatifyColors.text(context),
                    fontSize: SolatifyType.body,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l.seeOtherCityNote(city),
                  style: TextStyle(
                    color: muted,
                    fontSize: SolatifyType.caption,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: SolatifySpacing.xs),
          Icon(Icons.chevron_right_rounded, color: muted),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.name,
    required this.time,
    required this.isNext,
  });

  final String name;

  /// Null when it cannot be calculated.
  final DateTime? time;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final style = TextStyle(
      color: isNext
          ? SolatifyColors.accent(context)
          : SolatifyColors.text(context),
      fontSize: SolatifyType.body,
      fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.3,
    );
    final next = l.isEnglish ? 'Next' : 'Berikutnya';
    final formatted = switch (time) {
      final time? => context.clockTime(time),
      null => l.prayerTimeUnknown,
    };
    return Semantics(
      container: true,
      label: '$name, $formatted${isNext ? ', $next' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: SolatifySpacing.xs),
        child: Row(
          children: [
            Expanded(
              child: Text(isNext ? '$name · $next' : name, style: style),
            ),
            const SizedBox(width: SolatifySpacing.sm),
            Text(time == null ? '–' : formatted, style: style),
          ],
        ),
      ),
    );
  }
}
