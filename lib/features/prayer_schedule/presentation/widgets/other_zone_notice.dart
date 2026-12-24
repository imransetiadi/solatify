import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_zone_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';

/// After a journey: the phone has the clock of the new place, the prayer times
/// are still those of the old one. It changes nothing by itself. Takes no room
/// while both clocks agree or the user wants to keep the place.
class OtherZoneNotice extends ConsumerWidget {
  const OtherZoneNotice({super.key, this.margin = EdgeInsets.zero});

  /// Around the card, and not there when the card is not.
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(otherZoneProvider)) return const SizedBox.shrink();

    final l = AppLocalizations.of(context);
    final city = ref.watch(locationProvider.select((place) => place.city));
    final style = TextStyle(
      color: SolatifyColors.text(context),
      fontSize: SolatifyType.body,
      height: 1.4,
    );
    return Padding(
      padding: margin,
      child: GlassContainer(
        borderRadius: SolatifyRadius.lg,
        borderColor: SolatifyColors.warning(context).withValues(alpha: 0.45),
        padding: ResponsiveLayout.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.public,
                    size: SolatifyIconSize.cardIcon,
                    color: SolatifyColors.warning(context),
                  ),
                  const SizedBox(width: SolatifySpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.otherZoneTitle,
                          style: style.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: SolatifySpacing.xs),
                        Text(l.otherZoneNote(city), style: style),
                      ],
                    ),
                  ),
                ],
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
                    showManualLocationDialog(context);
                  },
                  child: Text(l.changeLocation),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, SolatifyTapTarget.min),
                  ),
                  onPressed: () {
                    SolatifyHaptics.selection();
                    ref.read(otherZoneProvider.notifier).keepPlace();
                  },
                  child: Text(l.keepPlace(city)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
