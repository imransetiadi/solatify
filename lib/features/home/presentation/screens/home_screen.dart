import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/core/widgets/page_title.dart';
import 'package:solatify/core/widgets/solatify_logo.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/schedule_question_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/no_prayer_times_notice.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/other_zone_notice.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_end_card.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/hijri_calendar/presentation/widgets/upcoming_event_card.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/home/presentation/providers/home_hijri_event_provider.dart';
import 'package:solatify/features/home/presentation/providers/home_ticks_provider.dart';
import 'package:solatify/features/home/presentation/providers/ramadan_moment_provider.dart';
import 'package:solatify/features/notifications/presentation/widgets/adhan_problem_notice.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_item_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_end.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Icon used for each prayer, shared by the Home list.
IconData _prayerIcon(String key) {
  switch (key) {
    case 'subuh':
      return Icons.brightness_5_rounded;
    case 'dzuhur':
      return Icons.wb_sunny_rounded;
    case 'ashar':
      return Icons.wb_twilight_rounded;
    case 'magrib':
      return Icons.nights_stay_rounded;
    case 'isya':
      return Icons.dark_mode_rounded;
    default:
      return Icons.access_time_rounded;
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final location = ref.watch(locationProvider);
    final countdownMarkers = ref.watch(
      countdownProvider.select(
        (state) => (
          nextPrayerKey: state.nextPrayerKey,
          nextPrayerAt: state.nextPrayerAt,
          activePrayerName: state.activePrayerName,
        ),
      ),
    );
    final prayerList = ref.watch(prayerListProvider);
    final today = ref.watch(
      prayerTimesProvider.select((times) => scheduleDate(times.todayTimes)),
    );
    final (:noTimesToday, :noTimesFromTomorrow) = ref.watch(
      prayerTimesProvider.select(
        (times) => (
          noTimesToday: times.noTimesToday,
          noTimesFromTomorrow: times.noTimesFromTomorrow,
        ),
      ),
    );
    final pagePadding = ResponsiveLayout.pagePadding(context);

    final ticks = ref.watch(homeTicksProvider);
    final lastNightIsha = ref.watch(lastNightIshaProvider).valueOrNull;

    final ramadan = ref.watch(ramadanMomentProvider);
    final ramadanEnd = ref.watch(ramadanEndProvider);

    return Scaffold(
      body: IslamicBackground(
        child: SafeArea(
          bottom: false,
          child: ResponsiveCenter(
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: pagePadding.copyWith(
                      top: ResponsiveLayout.pageTopGap,
                    ),
                    child: _HomeHeader(
                      location: location,
                      onChangeLocation: () {
                        SolatifyHaptics.selection();
                        showManualLocationDialog(context);
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: pagePadding.copyWith(
                      top: SolatifySpacing.lg,
                      bottom: SolatifySpacing.xs,
                    ),
                    child: Consumer(
                      builder: (context, ref, _) {
                        final countdown = ref.watch(countdownProvider);
                        if (countdown.nextPrayerKey.isEmpty &&
                            (noTimesToday || noTimesFromTomorrow)) {
                          return NoPrayerTimesNotice(
                            city: location.city,
                            days: noTimesToday
                                ? NoPrayerTimesDays.today
                                : NoPrayerTimesDays.fromTomorrow,
                          );
                        }
                        return _PrayerCountdownCard(countdown: countdown);
                      },
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: OtherZoneNotice(
                    margin: pagePadding.copyWith(
                      top: SolatifySpacing.md,
                      bottom: 0,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: AdhanProblemNotice(
                    margin: pagePadding.copyWith(
                      top: SolatifySpacing.md,
                      bottom: 0,
                    ),
                  ),
                ),
                if (today != null)
                  SliverToBoxAdapter(
                    child: ScheduleQuestionCard(
                      day: DateUtils.dateOnly(today),
                      margin: pagePadding.copyWith(
                        top: SolatifySpacing.md,
                        bottom: 0,
                      ),
                    ),
                  ),
                if (ramadanEnd != null && ramadanEnd.length == null)
                  _RamadanEndSection(ramadanEnd),
                if (ramadan != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: pagePadding.copyWith(
                        top: SolatifySpacing.md,
                        bottom: 0,
                      ),
                      child: RamadanCard.live(ramadan),
                    ),
                  ),
                // Once answered, the countdown matters more.
                if (ramadanEnd != null && ramadanEnd.length != null)
                  _RamadanEndSection(ramadanEnd),
                SliverToBoxAdapter(
                  child: UpcomingEventCard(
                    event: ref.watch(homeHijriEventProvider),
                    margin: pagePadding.copyWith(
                      top: SolatifySpacing.md,
                      bottom: 0,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: pagePadding.copyWith(
                      top: SolatifySpacing.xl,
                      bottom: SolatifySpacing.sm,
                    ),
                    child: _SectionTitle(
                      title: l.isEnglish ? 'Quick Access' : 'Akses Cepat',
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: pagePadding.left),
                    child: const _QuickAccessGrid(),
                  ),
                ),
                if (!noTimesToday) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: pagePadding.copyWith(
                        top: SolatifySpacing.xl,
                        bottom: SolatifySpacing.sm,
                      ),
                      child: _SectionTitle(
                        title: l.prayerSchedule,
                        trailing: TextButton(
                          onPressed: () => context.go(AppRoutes.schedule),
                          child: Text(l.isEnglish ? 'See all' : 'Lihat semua'),
                        ),
                      ),
                    ),
                  ),
                  if (lastNightIsha != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: pagePadding.left,
                        ).copyWith(bottom: SolatifySpacing.sm),
                        child: _LastNightIshaRow(
                          onTick: () => _togglePrayer(
                            context,
                            ref,
                            'isya',
                            isDone: true,
                            lastNight: lastNightIsha,
                          ),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: pagePadding.left),
                    sliver: prayerList.isEmpty
                        ? SliverToBoxAdapter(
                            child: SolatifyStateView.loading(
                              compact: true,
                              title: l.preparingPrayerSchedule,
                              description: l.countdownWaiting,
                            ),
                          )
                        : SliverList(
                            delegate: SliverChildBuilderDelegate((
                              context,
                              index,
                            ) {
                              final item = prayerList[index];
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: SolatifySpacing.sm,
                                ),
                                child: _PrayerRow(
                                  item: item,
                                  today: today,
                                  nextAt:
                                      countdownMarkers.nextPrayerKey == item.key
                                      ? countdownMarkers.nextPrayerAt
                                      : null,
                                  isActive:
                                      countdownMarkers.activePrayerName ==
                                      item.name,
                                  tick: ticks.isEmpty
                                      ? null
                                      : switch (ticks[item.key]) {
                                          // Keeps the times in one column.
                                          null => const SizedBox(
                                            width: SolatifyTapTarget.min,
                                          ),
                                          final isDone => _PrayerTick(
                                            prayerName: l.prayerName(item.key),
                                            isDone: isDone,
                                            onToggle: () => _togglePrayer(
                                              context,
                                              ref,
                                              item.key,
                                              isDone: !isDone,
                                            ),
                                          ),
                                        },
                                ),
                              );
                            }, childCount: prayerList.length),
                          ),
                  ),
                ],
                const SliverToBoxAdapter(
                  child: SizedBox(height: SolatifySpacing.bottomNav),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ticks or unticks a prayer in the tracker, without leaving Home. Of today,
/// or the Isha of the day [lastNight].
Future<void> _togglePrayer(
  BuildContext context,
  WidgetRef ref,
  String prayerKey, {
  required bool isDone,
  DateTime? lastNight,
}) async {
  final l = AppLocalizations.of(context);
  final before = lastNight == null
      ? ref.read(todayLogProvider).valueOrNull
      : null;
  isDone ? SolatifyHaptics.success() : SolatifyHaptics.light();
  final isSaved = await ref
      .read(todayLogProvider.notifier)
      .setPrayer(prayerKey, isDone: isDone, day: lastNight);
  if (!isSaved || !context.mounted) return;
  showPrayerTickMessage(
    context,
    label: lastNight == null ? l.prayerName(prayerKey) : l.ishaLastNight,
    isDone: isDone,
    onUndo: () {
      if (!context.mounted) return;
      SolatifyHaptics.selection();
      ref
          .read(todayLogProvider.notifier)
          .setPrayer(
            prayerKey,
            isDone: !isDone,
            status: before?.getPrayerStatus(prayerKey),
            day: lastNight,
          );
    },
  );
}

class _RamadanEndSection extends ConsumerWidget {
  const _RamadanEndSection(this.end);

  final RamadanEnd end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: ResponsiveLayout.pagePadding(
          context,
        ).copyWith(top: SolatifySpacing.md, bottom: 0),
        child: RamadanEndCard(
          end: end,
          onAnswer: (days) => ref
              .read(settingsProvider.notifier)
              .setRamadanLength(end.hijriYear, days),
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.location, required this.onChangeLocation});

  final LocationEntity location;
  final VoidCallback onChangeLocation;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = SolatifyColors.accent(context);
    final locationLabel = location.label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const SolatifyLogo(size: 52),
            const SizedBox(width: SolatifySpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.greeting,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: SolatifyColors.muted(context),
                      fontSize: SolatifyType.caption,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  PageTitle(
                    child: Text(
                      'Solatify',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: SolatifyColors.text(context),
                        fontSize: SolatifyType.heroTitle,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: SolatifySpacing.md),
        // Whole location row is one large, clearly tappable chip.
        GlassContainer(
          onTap: onChangeLocation,
          semanticLabel: l.isEnglish
              ? 'Location: $locationLabel'
              : 'Lokasi: $locationLabel',
          semanticHint: l.changeLocation,
          borderRadius: 999,
          borderColor: SolatifyColors.borderStrong(context),
          padding: const EdgeInsets.symmetric(
            horizontal: SolatifySpacing.md,
            vertical: SolatifySpacing.xs,
          ),
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: SolatifyTapTarget.min - 2 * SolatifySpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.place_rounded,
                    size: SolatifyIconSize.inline + 2,
                    color: accent,
                  ),
                  const SizedBox(width: SolatifySpacing.xs),
                  Flexible(
                    child: Text(
                      locationLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: SolatifyColors.text(context),
                        fontSize: SolatifyType.body,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: SolatifySpacing.sm),
                  AnimatedSwitcher(
                    transitionBuilder: SolatifyMotion.fade,
                    duration: SolatifyMotion.of(context, SolatifyMotion.fast),
                    child: location.isLoading
                        ? SizedBox.square(
                            key: const ValueKey('location-loading'),
                            dimension: SolatifyIconSize.inline,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                            ),
                          )
                        : Row(
                            key: const ValueKey('location-edit'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit_location_alt_outlined,
                                size: SolatifyIconSize.inline,
                                color: accent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l.isEnglish ? 'Change' : 'Ubah',
                                style: TextStyle(
                                  color: accent,
                                  fontSize: SolatifyType.caption,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.sectionTitle,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _QuickAccessItem {
  const _QuickAccessItem(
    this.label,
    this.icon,
    this.route, {
    this.isWithinTab = false,
  });

  final String label;
  final IconData icon;
  final String route;

  /// Opened on top of Home, so that Back leads here and not to its tab.
  final bool isWithinTab;
}

class _QuickAccessGrid extends StatelessWidget {
  const _QuickAccessGrid();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final items = [
      _QuickAccessItem(l.navQibla, Icons.explore_outlined, AppRoutes.qibla),
      // Same word in both languages; navTracker is too long for a tile.
      const _QuickAccessItem(
        'Tracker',
        Icons.task_alt_rounded,
        AppRoutes.tracker,
      ),
      _QuickAccessItem(l.navMosque, Icons.mosque_outlined, AppRoutes.mosque),
      _QuickAccessItem(
        l.isEnglish ? 'Dhikr' : 'Dzikir',
        Icons.auto_awesome_outlined,
        AppRoutes.dhikr,
        isWithinTab: true,
      ),
      _QuickAccessItem(l.navQuran, Icons.menu_book_outlined, AppRoutes.quran),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // 5 tiles in one row on typical phones and wider; 3 per row on very
        // narrow screens (e.g. 320px) so labels stay legible.
        final columns = constraints.maxWidth < 300 ? 3 : items.length;
        const spacing = SolatifySpacing.sm;
        final tileWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: tileWidth,
                child: _QuickAccessTile(item: item),
              ),
          ],
        );
      },
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({required this.item});

  final _QuickAccessItem item;

  @override
  Widget build(BuildContext context) {
    final accent = SolatifyColors.accent(context);

    return Tooltip(
      message: item.label,
      excludeFromSemantics: true,
      child: GlassContainer(
        borderRadius: SolatifyRadius.md,
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: SolatifySpacing.sm,
        ),
        onTap: () {
          SolatifyHaptics.selection();
          if (item.isWithinTab) {
            context.push(item.route);
          } else {
            context.go(item.route);
          }
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: SolatifyIconSize.cardBox,
              height: SolatifyIconSize.cardBox,
              decoration: BoxDecoration(
                color: SolatifyColors.accentSoft(context),
                borderRadius: SolatifyRadius.icon,
              ),
              child: Icon(
                item.icon,
                color: accent,
                size: SolatifyIconSize.cardIcon,
              ),
            ),
            const SizedBox(height: SolatifySpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                style: TextStyle(
                  color: SolatifyColors.text(context),
                  fontSize: SolatifyType.caption,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.item,
    required this.today,
    required this.nextAt,
    required this.isActive,
    this.tick,
  });

  final PrayerItemEntity item;

  /// A moment on the date of the schedule, see [scheduleDate].
  final DateTime? today;

  /// When this prayer is the next one: its time, after Isha that of tomorrow.
  final DateTime? nextAt;
  final bool isActive;

  /// At the end of the row, for those who use the tracker.
  final Widget? tick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = SolatifyColors.accent(context);
    final time = item.time;
    final name = time == null
        ? l.prayerName(item.key)
        : l.prayerNameOn(item.key, time);
    final isNext = nextAt != null;
    final isTomorrow = switch ((nextAt, time, today)) {
      // The next Fajr can begin tonight, before midnight.
      (final next?, final time?, final today?) =>
        next.isAfter(time) && !DateUtils.isSameDay(next, today),
      _ => false,
    };
    final shownTime = nextAt ?? time;
    final formattedTime = shownTime == null
        ? '–'
        : context.clockTime(shownTime);
    final highlighted = isActive || isNext;

    final String? badge = isActive
        ? (l.isEnglish ? 'Now' : 'Sekarang')
        : isTomorrow
        ? (l.isEnglish ? 'Tomorrow' : 'Besok')
        : isNext
        ? (l.isEnglish ? 'Next' : 'Berikutnya')
        : null;

    final semanticsLabel = [
      name,
      shownTime == null ? l.prayerTimeUnknown : formattedTime,
      if (badge != null) badge,
    ].join(', ');

    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      fillColor: isActive
          ? Color.alphaBlend(
              SolatifyColors.accentSoft(context),
              SolatifyColors.softSurface(context),
            )
          : null,
      borderColor: isActive
          ? SolatifyColors.borderStrong(context)
          : isNext
          ? accent.withValues(alpha: 0.30)
          : null,
      padding: const EdgeInsets.only(left: SolatifySpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              label: semanticsLabel,
              excludeSemantics: true,
              child: Padding(
                padding: EdgeInsets.only(
                  top: SolatifySpacing.md,
                  bottom: SolatifySpacing.md,
                  right: tick == null ? SolatifySpacing.lg : 0,
                ),
                child: Row(
                  children: [
                    Container(
                      width: SolatifyIconSize.cardBox,
                      height: SolatifyIconSize.cardBox,
                      decoration: BoxDecoration(
                        color: highlighted
                            ? accent
                            : SolatifyColors.raisedSurface(context),
                        borderRadius: SolatifyRadius.icon,
                      ),
                      child: Icon(
                        _prayerIcon(item.key),
                        size: SolatifyIconSize.cardIcon,
                        color: highlighted
                            ? SolatifyColors.onAccent(context)
                            : SolatifyColors.muted(context),
                      ),
                    ),
                    const SizedBox(width: SolatifySpacing.md),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: SolatifySpacing.sm,
                        runSpacing: 4,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              color: isActive
                                  ? accent
                                  : SolatifyColors.text(context),
                              fontSize: SolatifyType.cardTitle,
                              fontWeight: isActive
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                          AnimatedSwitcher(
                            transitionBuilder: SolatifyMotion.fade,
                            duration: SolatifyMotion.of(
                              context,
                              SolatifyMotion.medium,
                            ),
                            child: badge == null
                                ? const SizedBox.shrink(
                                    key: ValueKey('no-badge'),
                                  )
                                : _StatusBadge(
                                    key: ValueKey(badge),
                                    label: badge,
                                    filled: isActive,
                                  ),
                          ),
                          if (shownTime == null)
                            Text(
                              l.prayerTimeUnknown,
                              style: TextStyle(
                                color: SolatifyColors.muted(context),
                                fontSize: SolatifyType.caption,
                                height: 1.3,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: SolatifySpacing.sm),
                    Text(
                      formattedTime,
                      style: TextStyle(
                        color: highlighted
                            ? accent
                            : SolatifyColors.text(context),
                        fontSize: SolatifyType.sectionTitle,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ?tick,
        ],
      ),
    );
  }
}

/// Above the prayers of the new day, see [lastNightIshaProvider].
class _LastNightIshaRow extends StatelessWidget {
  const _LastNightIshaRow({required this.onTick});

  final VoidCallback onTick;

  @override
  Widget build(BuildContext context) {
    final name = AppLocalizations.of(context).ishaLastNight;
    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: const EdgeInsets.only(left: SolatifySpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: SolatifySpacing.md),
              child: Row(
                children: [
                  Container(
                    width: SolatifyIconSize.cardBox,
                    height: SolatifyIconSize.cardBox,
                    decoration: BoxDecoration(
                      color: SolatifyColors.raisedSurface(context),
                      borderRadius: SolatifyRadius.icon,
                    ),
                    child: Icon(
                      _prayerIcon('isya'),
                      size: SolatifyIconSize.cardIcon,
                      color: SolatifyColors.muted(context),
                    ),
                  ),
                  const SizedBox(width: SolatifySpacing.md),
                  Expanded(
                    // The box beside it says it too.
                    child: ExcludeSemantics(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: SolatifyColors.text(context),
                          fontSize: SolatifyType.cardTitle,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _PrayerTick(prayerName: name, isDone: false, onToggle: onTick),
        ],
      ),
    );
  }
}

class _PrayerTick extends StatelessWidget {
  const _PrayerTick({
    required this.prayerName,
    required this.isDone,
    required this.onToggle,
  });

  final String prayerName;
  final bool isDone;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      checked: isDone,
      label: AppLocalizations.of(context).prayerPrayed(prayerName),
      onTap: onToggle,
      excludeSemantics: true,
      child: IconButton(
        constraints: const BoxConstraints(
          minWidth: SolatifyTapTarget.min,
          minHeight: SolatifyTapTarget.min,
        ),
        onPressed: onToggle,
        icon: Icon(
          isDone
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 26,
          color: isDone
              ? SolatifyColors.success(context)
              : SolatifyColors.muted(context),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({super.key, required this.label, required this.filled});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final accent = SolatifyColors.accent(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: filled ? accent : SolatifyColors.accentSoft(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          color: filled ? SolatifyColors.onAccent(context) : accent,
          fontSize: SolatifyType.eyebrow,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// The seconds of the countdown. They change on their own, so that not all of
/// Home is laid out and painted again each second.
class _TickingTime extends StatelessWidget {
  const _TickingTime(this.time);

  final String time;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Takes the room, which is the same for every time.
        const Opacity(opacity: 0, child: _TimeDigits('00:00:00')),
        Positioned.fill(child: RepaintBoundary(child: _TimeDigits(time))),
      ],
    );
  }
}

class _TimeDigits extends StatelessWidget {
  const _TimeDigits(this.time);

  final String time;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        time,
        style: TextStyle(
          color: SolatifyColors.accent(context),
          fontSize: 38,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _PrayerCountdownCard extends StatelessWidget {
  const _PrayerCountdownCard({required this.countdown});

  final CountdownState countdown;

  String _nextName(AppLocalizations l) => switch (countdown.nextPrayerAt) {
    null => l.prayerName(countdown.nextPrayerName),
    final at => l.prayerNameOn(countdown.nextPrayerKey, at),
  };

  String _spokenRemaining(AppLocalizations l) {
    final d = countdown.remainingDuration;
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final parts = <String>[];
    if (l.isEnglish) {
      if (hours > 0) parts.add('$hours ${hours == 1 ? 'hour' : 'hours'}');
      parts.add('$minutes ${minutes == 1 ? 'minute' : 'minutes'}');
      return '${parts.join(' ')} left until '
          '${_nextName(l)}';
    }
    if (hours > 0) parts.add('$hours jam');
    parts.add('$minutes menit');
    return 'Sisa ${parts.join(' ')} menuju '
        '${_nextName(l)}';
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isWaitingForSchedule = countdown.nextPrayerKey.isEmpty;
    final accent = SolatifyColors.accent(context);
    final muted = SolatifyColors.muted(context);

    return GlassContainer(
      borderColor: SolatifyColors.borderStrong(context),
      padding: const EdgeInsets.fromLTRB(
        SolatifySpacing.lg + 2,
        SolatifySpacing.lg + 2,
        SolatifySpacing.lg + 2,
        SolatifySpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: SolatifyIconSize.cardBox,
                height: SolatifyIconSize.cardBox,
                decoration: BoxDecoration(
                  color: SolatifyColors.accentSoft(context),
                  borderRadius: SolatifyRadius.icon,
                ),
                child: Icon(
                  Icons.timer_outlined,
                  color: accent,
                  size: SolatifyIconSize.cardIcon,
                ),
              ),
              const SizedBox(width: SolatifySpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWaitingForSchedule
                          ? l.preparingPrayerSchedule
                          : l.headingToPrayer(_nextName(l)),
                      style: TextStyle(
                        color: SolatifyColors.text(context),
                        fontSize: SolatifyType.cardTitle,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isWaitingForSchedule
                          ? l.countdownWaiting
                          : countdown.activePrayerName.isEmpty &&
                                countdown.sunrise != null
                          ? l.fajrEndedAtSunrise(
                              context.clockTime(countdown.sunrise!),
                            )
                          : l.currentPrayerTime(
                              l.prayerName(countdown.activePrayerName),
                            ),
                      style: TextStyle(
                        color: muted,
                        fontSize: SolatifyType.caption,
                      ),
                    ),
                  ],
                ),
              ),
              if (countdown.nextPrayerAt case final nextPrayerAt?) ...[
                const SizedBox(width: SolatifySpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SolatifySpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SolatifyColors.accentSoft(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    context.clockTime(nextPrayerAt),
                    style: TextStyle(
                      color: accent,
                      fontSize: SolatifyType.caption,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: SolatifySpacing.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: SolatifySpacing.lg,
              vertical: SolatifySpacing.md,
            ),
            decoration: BoxDecoration(
              color: SolatifyColors.accentSoft(context),
              borderRadius: SolatifyRadius.compactCard,
              border: Border.all(color: SolatifyColors.border(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Part of what is read for the countdown below.
                ExcludeSemantics(
                  child: Text(
                    l.remainingTime,
                    style: TextStyle(
                      color: muted,
                      fontSize: SolatifyType.caption,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: SolatifySpacing.xs),
                AnimatedSwitcher(
                  transitionBuilder: SolatifyMotion.fade,
                  duration: SolatifyMotion.of(context, SolatifyMotion.medium),
                  child: isWaitingForSchedule
                      ? Padding(
                          key: const ValueKey('countdown-waiting'),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: accent,
                              semanticsLabel: l.preparingPrayerSchedule,
                            ),
                          ),
                        )
                      : Semantics(
                          key: const ValueKey('countdown-ready'),
                          label: _spokenRemaining(l),
                          excludeSemantics: true,
                          child: _TickingTime(countdown.formattedTime),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
