import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/header_above_list.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_screen_scaffold.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_calendar_provider.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_question_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

String _hijriDateLabel(AppLocalizations l, HijriEvent event) => hijriDateLabel(
  day: event.hijriDay,
  month: event.hijriMonth,
  year: event.hijriYear,
  isEnglish: l.isEnglish,
);

class HijriCalendarScreen extends ConsumerWidget {
  const HijriCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final eventsAsync = ref.watch(upcomingHijriEventsProvider);
    final today = ref.watch(todayProvider);
    final saudiDates = ref.watch(saudiDatesProvider).valueOrNull ?? const {};

    return SolatifyScreenScaffold(
      title: l.isEnglish ? 'Hijri Calendar' : 'Kalender Hijriah',
      backRoute: AppRoutes.islamicContent,
      padding: ResponsiveLayout.pagePadding(context).copyWith(top: 16),
      child: HeaderAboveList(
        isLoading: !eventsAsync.hasValue,
        itemCount: eventsAsync.value?.length,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.event,
                    size: 20,
                    color: SolatifyColors.accent(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l.isEnglish
                          ? 'Upcoming Islamic Holidays & Events'
                          : 'Hari Raya & Event Islam Mendatang',
                      style: TextStyle(
                        fontSize: SolatifyType.sectionTitle,
                        fontWeight: FontWeight.bold,
                        color: SolatifyColors.text(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l.hijriCalendarNote(
                ref.watch(settingsProvider.select((s) => s.hijriDayAdjustment)),
                ref.watch(settingsProvider.select((s) => s.hijriMonths)),
              ),
              style: TextStyle(
                fontSize: 12,
                color: SolatifyColors.muted(context),
              ),
            ),
            const SizedBox(height: SolatifySpacing.md),
          ],
        ),
        slivers: [
          eventsAsync.when(
            data: (events) {
              if (events.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: SolatifyStateView.empty(
                    title: l.isEnglish
                        ? 'No Hijri events'
                        : 'Tidak ada event Hijriah',
                    description: l.isEnglish
                        ? 'There are no upcoming events in the Hijri calendar yet.'
                        : 'Belum ada event mendatang di kalender Hijriah.',
                    icon: Icons.event_busy_outlined,
                    compact: true,
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.only(
                  bottom: ResponsiveLayout.bottomSafeGap,
                ),
                sliver: SliverList.builder(
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final event = events[index];
                    final days = calendarDaysBetween(
                      today,
                      event.gregorianDate,
                    );
                    return _HijriEventCard(
                      event: event,
                      saudiDate: saudiDates[event.id],
                      daysUntil: days,
                      isNext: index == 0,
                    );
                  },
                ),
              );
            },
            loading: () => SliverFillRemaining(
              hasScrollBody: false,
              child: SolatifyStateView.loading(
                title: l.isEnglish
                    ? 'Loading Hijri calendar'
                    : 'Memuat kalender Hijriah',
                description: l.isEnglish
                    ? 'Preparing upcoming Hijri events.'
                    : 'Menyiapkan event Hijriah mendatang.',
              ),
            ),
            error: (error, stackTrace) {
              debugPrint('Hijri events failed to load: $error');
              return SliverFillRemaining(
                hasScrollBody: false,
                child: SolatifyStateView.error(
                  title: l.tr('Gagal memuat event Hijriah'),
                  description: l.isEnglish
                      ? 'Please try again.'
                      : 'Silakan coba lagi.',
                  actionLabel: l.isEnglish ? 'Try again' : 'Coba lagi',
                  onAction: () => ref.invalidate(hijriEventsProvider),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HijriEventCard extends StatelessWidget {
  const _HijriEventCard({
    required this.event,
    required this.saudiDate,
    required this.daysUntil,
    required this.isNext,
  });

  final HijriEvent event;

  /// Where it is another one, for who is in Saudi Arabia.
  final DateTime? saudiDate;
  final int daysUntil;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = l.isEnglish ? 'en_US' : 'id_ID';
    final accent = SolatifyColors.accent(context);
    final textColor = SolatifyColors.text(context);
    final muted = SolatifyColors.muted(context);
    final dateStr = DateFormat(
      'EEEE, d MMMM yyyy',
      locale,
    ).format(event.gregorianDate);
    final saudiDate = this.saudiDate;
    final monthShort = DateFormat('MMM', locale).format(event.gregorianDate);
    final countdown = hijriCountdownLabel(daysUntil, isEnglish: l.isEnglish);

    return GlassContainer(
      margin: const EdgeInsets.symmetric(vertical: 6),
      borderRadius: SolatifyRadius.lg,
      borderColor: isNext ? SolatifyColors.borderStrong(context) : null,
      padding: SolatifySpacing.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Gregorian date badge.
              ExcludeSemantics(
                child: Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: isNext ? accent : SolatifyColors.accentSoft(context),
                    borderRadius: SolatifyRadius.icon,
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${event.gregorianDate.day}',
                        style: TextStyle(
                          fontSize: SolatifyType.heroTitle,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          color: isNext
                              ? SolatifyColors.onAccent(context)
                              : accent,
                        ),
                      ),
                      Text(
                        monthShort.toUpperCase(),
                        style: TextStyle(
                          fontSize: SolatifyType.eyebrow,
                          fontWeight: FontWeight.w700,
                          color: isNext
                              ? SolatifyColors.onAccent(context)
                              : accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: SolatifySpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (isNext)
                          _Badge(
                            label: l.isEnglish ? 'Next' : 'Terdekat',
                            icon: Icons.near_me_outlined,
                            color: accent,
                          ),
                        _Badge(
                          label: countdown,
                          icon: Icons.schedule_rounded,
                          color: daysUntil <= 7
                              ? SolatifyColors.warning(context)
                              : muted,
                        ),
                        if (event.isImportant)
                          _Badge(
                            label: l.isEnglish ? 'Important' : 'Penting',
                            icon: Icons.star_rounded,
                            color: SolatifyColors.success(context),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      header: true,
                      child: Text(
                        l.tr(event.nameId),
                        style: TextStyle(
                          fontSize: SolatifyType.sectionTitle,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (event.nameAr.isNotEmpty) ...[
            const SizedBox(height: SolatifySpacing.sm),
            SizedBox(
              width: double.infinity,
              child: Text(
                event.nameAr,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                locale: const Locale('ar'),
                style: TextStyle(
                  fontFamily: arabicFontFamily,
                  fontSize: 22,
                  height: 1.6,
                  color: SolatifyColors.text(context),
                ),
              ),
            ),
          ],
          const SizedBox(height: SolatifySpacing.xs),
          _InfoRow(
            icon: Icons.brightness_3_outlined,
            text: _hijriDateLabel(l, event),
            color: textColor,
            bold: true,
          ),
          const SizedBox(height: 4),
          _InfoRow(icon: Icons.calendar_today, text: dateStr, color: muted),
          if (saudiDate != null) ...[
            const SizedBox(height: 4),
            _InfoRow(
              icon: Icons.place_outlined,
              text: l.dateInSaudiArabia(
                DateFormat('EEEE, d MMMM', locale).format(saudiDate),
              ),
              color: textColor,
            ),
          ],
          const SizedBox(height: SolatifySpacing.sm),
          Text(
            l.tr(event.description),
            style: TextStyle(
              fontSize: SolatifyType.body,
              color: textColor,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    required this.color,
    this.bold = false,
  });

  final IconData icon;
  final String text;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: ExcludeSemantics(
            child: Icon(icon, size: 14, color: SolatifyColors.accent(context)),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: SolatifyType.body,
              color: color,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.icon, required this.color});

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: SolatifyColors.labelLayer(context, color),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 12, color: color)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: SolatifyType.eyebrow,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
