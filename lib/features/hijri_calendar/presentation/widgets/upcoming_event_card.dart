import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_question_provider.dart';

/// The next day to get ready for, such as Ashura, in the few days before it.
/// Opens the Hijri calendar, which explains the day and that its date is an
/// estimate. Takes no room on other days.
class UpcomingEventCard extends ConsumerWidget {
  const UpcomingEventCard({
    super.key,
    required this.event,
    this.margin = EdgeInsets.zero,
  });

  final HijriEvent? event;

  /// Around the card, and not there when the card is not.
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = this.event;
    if (event == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final countdown = hijriCountdownLabel(
      calendarDaysBetween(ref.watch(todayProvider), event.gregorianDate),
      isEnglish: l.isEnglish,
    );
    final format = DateFormat('EEEE, d MMMM', l.isEnglish ? 'en_US' : 'id_ID');
    final date = format.format(event.gregorianDate);
    final saudiDate = ref.watch(
      saudiDatesProvider.select((dates) => dates.valueOrNull?[event.id]),
    );

    return GlassContainer(
      margin: margin,
      borderRadius: SolatifyRadius.lg,
      padding: ResponsiveLayout.cardPadding,
      onTap: () {
        SolatifyHaptics.selection();
        context.push(AppRoutes.hijriCalendar);
      },
      child: Row(
        children: [
          Container(
            width: SolatifyIconSize.cardBox,
            height: SolatifyIconSize.cardBox,
            decoration: BoxDecoration(
              color: SolatifyColors.accentSoft(context),
              borderRadius: SolatifyRadius.icon,
            ),
            child: Icon(
              Icons.event_outlined,
              color: SolatifyColors.accent(context),
              size: SolatifyIconSize.cardIcon,
            ),
          ),
          const SizedBox(width: SolatifySpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.tr(event.nameId),
                  style: TextStyle(
                    color: SolatifyColors.text(context),
                    fontSize: SolatifyType.body,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$countdown, $date',
                  style: TextStyle(
                    color: SolatifyColors.muted(context),
                    fontSize: SolatifyType.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (saudiDate != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    l.dateInSaudiArabia(format.format(saudiDate)),
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontSize: SolatifyType.caption,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: SolatifyColors.subtle(context),
          ),
        ],
      ),
    );
  }
}
