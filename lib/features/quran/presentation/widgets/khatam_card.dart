import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_choice_sheet.dart';

/// Asks when to finish and saves the target. Ticks that are already there
/// stay, unless all 30 were done.
Future<void> chooseKhatamTarget(BuildContext context, WidgetRef ref) async {
  SolatifyHaptics.selection();
  final l = AppLocalizations.of(context);
  final today = DateUtils.dateOnly(DateTime.now());
  final current = ref.read(khatamPlanProvider);
  final finished = current == null || current.isComplete
      ? const <int, DateTime>{}
      : current.finished;
  final endOfRamadan = endOfRamadanNear(
    today,
    hijriDayAdjustment: ref.read(settingsProvider).hijriDayAdjustment,
  );

  SettingsChoice<DateTime?> choice(String label, DateTime lastDay) =>
      SettingsChoice(
        value: lastDay,
        label: label,
        description: l.khatamUntil(_date(l, lastDay)),
      );
  final lastDay = await showSettingsChoiceSheet<DateTime?>(
    context: context,
    title: l.khatamWhen,
    selected: finished.isEmpty ? null : current?.lastDay,
    choices: [
      if (endOfRamadan != null) choice(l.khatamEndOfRamadan, endOfRamadan),
      for (final days in [30, 60, 90])
        choice(l.khatamDays(days), addCalendarDays(today, days - 1)),
    ],
  );
  if (lastDay == null) return;
  await ref
      .read(khatamPlanProvider.notifier)
      .set(KhatamPlan(lastDay: lastDay, finished: finished));
}

String _date(AppLocalizations l, DateTime day) =>
    DateFormat.yMMMd(l.isEnglish ? 'en_US' : 'id_ID').format(day);

/// Today's part and the progress. Shows nothing without a target.
class KhatamCard extends ConsumerStatefulWidget {
  const KhatamCard({super.key, required this.onOpenPart});

  /// Called with the juz of the current part, never empty.
  final ValueChanged<List<int>> onOpenPart;

  @override
  ConsumerState<KhatamCard> createState() => _KhatamCardState();
}

class _KhatamCardState extends ConsumerState<KhatamCard> {
  /// The app may come back on another day.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _remove(KhatamPlan plan) async {
    SolatifyHaptics.selection();
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(khatamPlanProvider.notifier);
    await notifier.set(null);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.khatamRemoved),
          persist: false,
          action: SnackBarAction(
            label: l.undo,
            onPressed: () => notifier.set(plan),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(khatamPlanProvider);
    if (plan == null) return const SizedBox.shrink();

    final l = AppLocalizations.of(context);
    final accent = AppTheme.readableAccent(context);
    final today = DateTime.now();
    final part = plan.partOn(today);

    final String headline;
    if (plan.isComplete) {
      headline = l.khatamComplete;
    } else if (part == null) {
      headline = l.khatamLeft(plan.juzLeft);
    } else if (part.juz.isEmpty) {
      headline = l.khatamTodayDone;
    } else if (calendarDaysBetween(today, part.dueBy) == 0) {
      headline = l.khatamToday(juzListText(part.juz));
    } else {
      headline = l.khatamPartUntil(
        juzListText(part.juz),
        DateFormat('EEEE', l.isEnglish ? 'en_US' : 'id_ID').format(part.dueBy),
      );
    }
    final progress = [
      l.khatamProgress(plan.finished.length),
      if (part != null) l.khatamUntil(_date(l, plan.lastDay)),
    ].join(' · ');
    final juz = part?.juz ?? const [];

    return Padding(
      padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
      child: GlassContainer(
        borderRadius: SolatifyRadius.md,
        padding: const EdgeInsets.fromLTRB(
          SolatifySpacing.md,
          SolatifySpacing.xs,
          SolatifySpacing.xs,
          SolatifySpacing.md,
        ),
        onTap: juz.isEmpty ? null : () => widget.onOpenPart(juz),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: SolatifySpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.khatamTitle.toUpperCase(),
                      style: TextStyle(
                        color: accent,
                        fontSize: SolatifyType.eyebrow,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      headline,
                      style: TextStyle(
                        color: SolatifyColors.text(context),
                        fontSize: SolatifyType.cardTitle,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: SolatifySpacing.xs),
                    ExcludeSemantics(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: plan.finished.length / KhatamPlan.totalJuz,
                          minHeight: 4,
                          color: accent,
                          backgroundColor: SolatifyColors.raisedSurface(
                            context,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: SolatifySpacing.xs),
                    Text(
                      progress,
                      style: TextStyle(
                        color: SolatifyColors.muted(context),
                        fontSize: SolatifyType.caption,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: l.khatamOptions,
              icon: Icon(
                Icons.more_vert_rounded,
                color: SolatifyColors.muted(context),
              ),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () => chooseKhatamTarget(context, ref),
                  child: Text(plan.isComplete ? l.khatamNew : l.khatamChange),
                ),
                PopupMenuItem(
                  value: () => _remove(plan),
                  child: Text(l.khatamRemove),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The way to a first target, on top of the juz list.
class KhatamStartTile extends ConsumerWidget {
  const KhatamStartTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: ResponsiveLayout.listCardPadding,
      onTap: () => chooseKhatamTarget(context, ref),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.flag_outlined,
              color: AppTheme.readableAccent(context),
              size: SolatifyIconSize.heroIcon,
            ),
          ),
          const SizedBox(width: SolatifySpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.khatamStart,
                  style: TextStyle(
                    color: SolatifyColors.text(context),
                    fontSize: SolatifyType.body,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l.khatamStartNote,
                  style: TextStyle(
                    color: SolatifyColors.muted(context),
                    fontSize: SolatifyType.caption,
                    height: 1.3,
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
