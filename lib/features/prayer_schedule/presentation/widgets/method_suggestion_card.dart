import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Offers the method commonly used in [country], or the one closest to a
/// timetable published there. It never changes the setting
/// by itself: "Use it" applies the method, "Keep current" dismisses the offer,
/// and either answer hides the card everywhere it is shown.
class MethodSuggestionCard extends ConsumerWidget {
  const MethodSuggestionCard({
    super.key,
    required this.country,
    required this.method,
  });

  final String country;
  final String method;

  /// A method to suggest, or null: only before the user has chosen one, only
  /// where the country has a well-established method, and never the method
  /// already in use.
  static String? pendingFor(SettingsState settings, String country) {
    if (settings.methodSuggestionDismissed) return null;
    final suggested = suggestCalculationMethod(country);
    if (suggested == null || suggested == settings.calculationMethod) {
      return null;
    }
    return suggested;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final notifier = ref.read(settingsProvider.notifier);
    final countryName = country.contains(',')
        ? country.split(',').last.trim()
        : country;
    final methodName = calculationMethodLabels[method] ?? method;
    final timetable = timetableBehindSuggestion(country);
    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              timetable == null
                  ? l.methodSuggestionTitle(countryName, methodName)
                  : l.closestMethodTitle(countryName, methodName, timetable),
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.body,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: SolatifySpacing.sm),
          Wrap(
            spacing: SolatifySpacing.sm,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, SolatifyTapTarget.min),
                ),
                onPressed: () {
                  SolatifyHaptics.selection();
                  notifier.updateCalculationMethod(method);
                },
                child: Text(l.methodSuggestionUse),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, SolatifyTapTarget.min),
                ),
                onPressed: () {
                  SolatifyHaptics.selection();
                  notifier.dismissMethodSuggestion();
                },
                child: Text(l.methodSuggestionKeep),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
