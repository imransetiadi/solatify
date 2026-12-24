import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/widgets/arabic_text_block.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_screen_scaffold.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/dhikr/domain/models/dhikr_model.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_provider.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_tally_provider.dart';
import 'package:solatify/features/dhikr/presentation/widgets/dhikr_tally_view.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';

/// The first of the prayer [times] after [now], or midnight where the sun is
/// too low or too high for prayer times.
@visibleForTesting
DateTime nextPrayerStart(DateTime now, Iterable<DateTime> times) =>
    times
        .where((time) => time.isAfter(now))
        .fold<DateTime?>(
          null,
          (first, time) => first == null || time.isBefore(first) ? time : first,
        ) ??
    DateTime(now.year, now.month, now.day + 1);

/// The tabs of the dhikr page, in their order.
enum DhikrTab { morning, evening, afterPrayer, tally }

/// Morning & evening dhikr reader with a tap counter per item, saved per day,
/// the same for the dhikr after the prayer, saved until the next prayer time,
/// and a free counter.
class DhikrScreen extends ConsumerStatefulWidget {
  const DhikrScreen({super.key, this.startTab});

  /// Which tab opens first; by default the morning one, from Ashar on the
  /// evening one.
  final DhikrTab? startTab;

  @override
  ConsumerState<DhikrScreen> createState() => _DhikrScreenState();
}

class _DhikrScreenState extends ConsumerState<DhikrScreen>
    with RestorationMixin {
  final Map<DhikrTab, Map<int, int>> _counts = {
    DhikrTab.morning: {},
    DhikrTab.evening: {},
    DhikrTab.afterPrayer: {},
  };

  static const _storagePrefix = 'dhikr_counts_';
  static const _afterPrayerKey = 'dhikr_after_prayer';

  /// The day the counts on screen belong to. Someone counting at midnight
  /// goes on with that day; coming back to the app later starts the new one.
  late DateTime _day;

  /// The next prayer time, when the counts after the prayer start again from
  /// zero. Like [_day] it only changes when the page or the app is opened.
  late DateTime _afterPrayerUntil;
  late DhikrTab _startTab;

  /// The open tab with its day, for when Android ends the app meanwhile.
  final RestorableStringN _keptTab = RestorableStringN(null);
  late final AppLifecycleListener _lifecycle;

  /// Counts are kept per day, so leaving the screen (switching tabs, a call,
  /// the OS killing the app) no longer loses them, and a new day starts at 0.
  static String _keyOf(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$_storagePrefix${date.year}-$month-$day';
  }

  DateTime _now() => ref.read(clockProvider)();

  @override
  void initState() {
    super.initState();
    _startDay();
    _startPrayer();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _keptTab.dispose();
    super.dispose();
  }

  @override
  String get restorationId => 'dhikr';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_keptTab, 'tab');
    for (final tab in DhikrTab.values) {
      if (_keptTab.value == _keptNameOf(tab)) _startTab = tab;
    }
  }

  String _keptNameOf(DhikrTab tab) => '${_keyOf(_day)} ${tab.name}';

  void _onResume() {
    final newDay = !DateUtils.isSameDay(_now(), _day);
    if (newDay) {
      ref.read(prayerTimesProvider.notifier).refreshIfStale();
    }
    final newPrayer = !_now().isBefore(_afterPrayerUntil);
    if (!newDay && !newPrayer) return;
    // Its "Undo" would bring back a count of the day or the prayer before.
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
    setState(() {
      if (newDay) _startDay();
      if (newPrayer) _startPrayer();
    });
  }

  void _startDay() {
    _day = DateUtils.dateOnly(_now());
    _startTab =
        widget.startTab ??
        (_isAfterAshar() ? DhikrTab.evening : DhikrTab.morning);
    _restoreCounts();
  }

  bool _isAfterAshar() {
    final times = ref.read(prayerTimesProvider).todayTimes;
    // Where the sun is too low to calculate Asr, from Maghrib.
    final ashar = times['ashar'] ?? times['magrib'];
    return ashar != null && !_now().isBefore(ashar);
  }

  void _restoreCounts() {
    final stored = HiveService.getSetting(_keyOf(_day));
    for (final tab in [DhikrTab.morning, DhikrTab.evening]) {
      _restore(tab, stored is Map ? stored[tab.name] : null);
    }
  }

  void _startPrayer() {
    final times = ref.read(prayerTimesProvider);
    final now = _now();
    _afterPrayerUntil = nextPrayerStart(now, [
      ...times.lateTimes.values,
      ...times.todayTimes.values,
      ...times.tomorrowTimes.values,
    ]);
    final stored = HiveService.getSetting(_afterPrayerKey);
    _restore(DhikrTab.afterPrayer, null);
    if (stored is! Map) return;
    final until = switch (stored['until']) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      _ => null,
    };
    if (until == null || !now.isBefore(until)) return;
    _afterPrayerUntil = until;
    _restore(DhikrTab.afterPrayer, stored['counts']);
  }

  void _restore(DhikrTab tab, Object? raw) {
    _counts[tab]!
      ..clear()
      ..addAll({
        if (raw is Map)
          for (final entry in raw.entries)
            if (int.tryParse('${entry.key}') case final id?)
              if (entry.value is int) id: entry.value as int,
      });
  }

  Map<String, int> _toStored(DhikrTab tab) => {
    for (final e in _counts[tab]!.entries) '${e.key}': e.value,
  };

  Future<void> _persistCounts(DhikrTab tab) async {
    final box = HiveService.tryGetBox(HiveService.settingsBoxName);
    if (box == null) return;
    try {
      if (tab == DhikrTab.afterPrayer) {
        await box.put(_afterPrayerKey, {
          'until': _afterPrayerUntil.millisecondsSinceEpoch,
          'counts': _toStored(tab),
        });
        return;
      }
      final key = _keyOf(_day);
      await box.put(key, {
        for (final tab in [DhikrTab.morning, DhikrTab.evening])
          tab.name: _toStored(tab),
      });
      // Drop earlier days.
      final stale = box.keys
          .where((other) => '$other'.startsWith(_storagePrefix) && other != key)
          .toList();
      if (stale.isNotEmpty) await box.deleteAll(stale);
    } catch (e) {
      debugPrint('Saving dhikr counts failed: $e');
      reportCountNotSaved(e);
    }
  }

  /// Applies a change to the counts of [tab], redraws and saves them.
  void _update(DhikrTab tab, void Function(Map<int, int> counts) change) {
    setState(() => change(_counts[tab]!));
    _persistCounts(tab);
  }

  void _increment(DhikrTab tab, Dhikr dhikr) {
    final target = _targetOf(dhikr);
    final current = _counts[tab]![dhikr.id] ?? 0;
    if (current >= target) return;
    final next = current + 1;
    _update(tab, (counts) => counts[dhikr.id] = next);
    if (next >= target) {
      SolatifyHaptics.success();
    } else {
      SolatifyHaptics.selection();
    }
  }

  void _reset(DhikrTab tab, Dhikr dhikr) {
    final previous = _counts[tab]![dhikr.id] ?? 0;
    if (previous == 0) return;
    SolatifyHaptics.light();
    _update(tab, (counts) => counts.remove(dhikr.id));
    _showUndo(
      message: AppLocalizations.of(context).isEnglish
          ? '${dhikr.titleFor(english: true)} counter reset'
          : 'Hitungan ${dhikr.title} direset',
      onUndo: () => _update(tab, (counts) => counts[dhikr.id] = previous),
    );
  }

  void _resetAll(DhikrTab tab) {
    if (_counts[tab]!.isEmpty) return;
    final snapshot = Map<int, int>.of(_counts[tab]!);
    SolatifyHaptics.light();
    _update(tab, (counts) => counts.clear());
    _showUndo(
      message: AppLocalizations.of(context).isEnglish
          ? 'All counters reset'
          : 'Semua hitungan direset',
      onUndo: () => _update(tab, (counts) => counts.addAll(snapshot)),
    );
  }

  void _showUndo({required String message, required VoidCallback onUndo}) {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 4),
          // A SnackBar with an action persists by default; let it time out.
          persist: false,
          action: SnackBarAction(
            label: l.isEnglish ? 'Undo' : 'Urungkan',
            onPressed: () {
              if (mounted) onUndo();
            },
          ),
        ),
      );
  }

  Widget _list(
    DhikrTab tab,
    ProviderListenable<List<Dhikr>> provider, {
    String? note,
  }) => _DhikrListView(
    restorationId: _keptNameOf(tab),
    dhikrList: ref.watch(provider),
    counts: _counts[tab]!,
    note: note,
    onIncrement: (dhikr) => _increment(tab, dhikr),
    onReset: (dhikr) => _reset(tab, dhikr),
    onResetAll: () => _resetAll(tab),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DefaultTabController(
      // A new day opens on the tab that fits the time again.
      key: ValueKey(_day),
      length: DhikrTab.values.length,
      initialIndex: _startTab.index,
      child: SolatifyScreenScaffold(
        title: l.dhikr,
        backRoute: AppRoutes.islamicContent,
        padding: EdgeInsets.zero,
        bottom: TabBar(
          // Four names do not fit side by side on a small phone or with large
          // text: the bar scrolls there and stands in the middle elsewhere.
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          labelColor: SolatifyColors.accent(context),
          unselectedLabelColor: SolatifyColors.muted(context),
          indicatorColor: SolatifyColors.accent(context),
          labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          tabs: [
            Tab(
              icon: const Icon(Icons.wb_twilight_outlined, size: 18),
              iconMargin: const EdgeInsets.only(bottom: 2),
              text: l.dhikrMorningTab,
            ),
            Tab(
              icon: const Icon(Icons.nightlight_round, size: 18),
              iconMargin: const EdgeInsets.only(bottom: 2),
              text: l.dhikrEveningTab,
            ),
            Tab(
              icon: const Icon(Icons.mosque_outlined, size: 18),
              iconMargin: const EdgeInsets.only(bottom: 2),
              text: l.dhikrAfterPrayerTab,
            ),
            Tab(
              icon: const Icon(Icons.touch_app_outlined, size: 18),
              iconMargin: const EdgeInsets.only(bottom: 2),
              text: l.dhikrTallyTab,
            ),
          ],
        ),
        child: _TabWatcher(
          onChanged: (index) =>
              _keptTab.value = _keptNameOf(DhikrTab.values[index]),
          child: TabBarView(
            children: <Widget>[
              _list(DhikrTab.morning, morningDhikrProvider),
              _list(DhikrTab.evening, eveningDhikrProvider),
              _list(
                DhikrTab.afterPrayer,
                afterPrayerDhikrProvider,
                note: l.dhikrAfterPrayerNote,
              ),
              DhikrTallyView(showUndo: _showUndo),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tells which tab of the [DefaultTabController] above was opened, by a tap or
/// by a swipe.
class _TabWatcher extends StatefulWidget {
  const _TabWatcher({required this.onChanged, required this.child});

  final ValueChanged<int> onChanged;
  final Widget child;

  @override
  State<_TabWatcher> createState() => _TabWatcherState();
}

class _TabWatcherState extends State<_TabWatcher> {
  TabController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.of(context);
    if (controller == _controller) return;
    _controller?.removeListener(_tell);
    _controller = controller..addListener(_tell);
  }

  void _tell() => widget.onChanged(_controller!.index);

  @override
  void dispose() {
    _controller?.removeListener(_tell);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

int _targetOf(Dhikr dhikr) => dhikr.count < 1 ? 1 : dhikr.count;

class _DhikrListView extends StatelessWidget {
  const _DhikrListView({
    required this.restorationId,
    required this.dhikrList,
    required this.counts,
    required this.onIncrement,
    required this.onReset,
    required this.onResetAll,
    this.note,
  });

  /// Of this list on this day; the next one begins at its top.
  final String restorationId;
  final List<Dhikr> dhikrList;
  final Map<int, int> counts;

  /// Stands below the progress of the list.
  final String? note;
  final ValueChanged<Dhikr> onIncrement;
  final ValueChanged<Dhikr> onReset;
  final VoidCallback onResetAll;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (dhikrList.isEmpty) {
      return Padding(
        padding: ResponsiveLayout.pagePadding(context),
        child: SolatifyStateView.empty(
          title: l.isEnglish ? 'No dhikr yet' : 'Belum ada dzikir',
          description: l.isEnglish
              ? 'Dhikr readings will appear here once available.'
              : 'Bacaan dzikir akan tampil di sini saat tersedia.',
        ),
      );
    }

    final completed = dhikrList
        .where((dhikr) => (counts[dhikr.id] ?? 0) >= _targetOf(dhikr))
        .length;

    return ResponsiveCenter(
      child: ListView.builder(
        restorationId: restorationId,
        padding: ResponsiveLayout.pagePadding(
          context,
        ).copyWith(top: 16, bottom: ResponsiveLayout.bottomSafeGap),
        itemCount: dhikrList.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SessionProgressCard(
              completed: completed,
              total: dhikrList.length,
              canReset: counts.isNotEmpty,
              onResetAll: onResetAll,
              note: note,
            );
          }
          final dhikr = dhikrList[index - 1];
          return _DhikrCard(
            dhikr: dhikr,
            count: counts[dhikr.id] ?? 0,
            onIncrement: () => onIncrement(dhikr),
            onReset: () => onReset(dhikr),
          );
        },
      ),
    );
  }
}

class _SessionProgressCard extends StatelessWidget {
  const _SessionProgressCard({
    required this.completed,
    required this.total,
    required this.canReset,
    required this.onResetAll,
    this.note,
  });

  final int completed;
  final int total;
  final bool canReset;
  final VoidCallback onResetAll;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final done = total > 0 && completed >= total;
    final progressColor = done
        ? SolatifyColors.success(context)
        : SolatifyColors.accent(context);
    final label = l.isEnglish
        ? '$completed of $total completed'
        : '$completed dari $total selesai';

    return GlassContainer(
      margin: const EdgeInsets.only(bottom: SolatifySpacing.md),
      borderRadius: SolatifyRadius.md,
      padding: SolatifySpacing.compactCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  done ? Icons.check_circle_rounded : Icons.timelapse_rounded,
                  color: progressColor,
                  size: SolatifyIconSize.cardIcon,
                ),
              ),
              const SizedBox(width: SolatifySpacing.sm),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    done
                        ? (l.isEnglish
                              ? 'All done, may it be accepted'
                              : 'Semua selesai, semoga diterima')
                        : label,
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontWeight: FontWeight.w700,
                      fontSize: SolatifyType.body,
                    ),
                  ),
                ),
              ),
              if (canReset)
                TextButton.icon(
                  onPressed: onResetAll,
                  icon: const Icon(
                    Icons.restart_alt_rounded,
                    size: SolatifyIconSize.inline,
                  ),
                  label: Text(l.isEnglish ? 'Reset' : 'Ulang'),
                ),
            ],
          ),
          const SizedBox(height: SolatifySpacing.xs),
          _AnimatedProgressBar(
            value: total == 0 ? 0 : completed / total,
            color: progressColor,
          ),
          if (note case final note?) ...[
            const SizedBox(height: SolatifySpacing.sm),
            Text(
              note,
              style: TextStyle(
                color: SolatifyColors.muted(context),
                fontSize: SolatifyType.caption,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  const _DhikrCard({
    required this.dhikr,
    required this.count,
    required this.onIncrement,
    required this.onReset,
  });

  final Dhikr dhikr;
  final int count;
  final VoidCallback onIncrement;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final accent = SolatifyColors.accent(context);
    final textColor = SolatifyColors.text(context);
    final muted = SolatifyColors.muted(context);
    final target = _targetOf(dhikr);
    final done = count >= target;

    return GlassContainer(
      margin: const EdgeInsets.only(bottom: SolatifySpacing.md),
      borderRadius: SolatifyRadius.lg,
      borderColor: done ? SolatifyColors.success(context) : null,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  dhikr.titleFor(english: l.isEnglish),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: SolatifyType.sectionTitle,
                    height: 1.25,
                    color: textColor,
                  ),
                ),
              ),
              if (dhikr.count > 1)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SolatifyColors.accentSoft(context),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text(
                    l.isEnglish
                        ? 'Read ${dhikr.count}x'
                        : 'Dibaca ${dhikr.count}x',
                    style: TextStyle(
                      color: accent,
                      fontSize: SolatifyType.caption,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ArabicTextBlock(
            dhikr.arabicText,
            key: const Key('dhikr_arabic_text_block'),
          ),
          const SizedBox(height: 14),
          Text(
            dhikr.latinText,
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: muted,
              fontSize: SolatifyType.body,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            dhikr.meaningFor(english: l.isEnglish),
            style: TextStyle(
              color: textColor,
              fontSize: SolatifyType.body,
              height: 1.5,
            ),
          ),
          if (dhikr.noteFor(english: l.isEnglish).isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SolatifyColors.raisedSurface(context),
                borderRadius: SolatifyRadius.icon,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: SolatifyIconSize.inline,
                      color: muted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      dhikr.noteFor(english: l.isEnglish),
                      style: TextStyle(
                        fontSize: SolatifyType.caption,
                        height: 1.45,
                        color: muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _DhikrCounter(
            title: dhikr.titleFor(english: l.isEnglish),
            count: count,
            target: target,
            onIncrement: onIncrement,
            onReset: onReset,
          ),
        ],
      ),
    );
  }
}

/// Large, thumb-friendly counter: the whole pill is the tap target.
class _DhikrCounter extends StatelessWidget {
  const _DhikrCounter({
    required this.title,
    required this.count,
    required this.target,
    required this.onIncrement,
    required this.onReset,
  });

  final String title;
  final int count;
  final int target;
  final VoidCallback onIncrement;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final done = count >= target;
    final accent = SolatifyColors.accent(context);
    final success = SolatifyColors.success(context);
    final color = done ? success : accent;
    final hint = done ? (l.isEnglish ? 'Completed' : 'Selesai') : l.tapToCount;
    final semanticsValue = l.isEnglish
        ? '$count of $target${done ? ', completed' : ''}'
        : '$count dari $target${done ? ', selesai' : ''}';

    return Row(
      children: [
        Expanded(
          child: Semantics(
            // Its own part: every count is read aloud, and with the text above
            // in one piece all of that would be read again each time.
            container: true,
            button: true,
            enabled: !done,
            liveRegion: true,
            label: l.isEnglish ? 'Count $title' : 'Hitung $title',
            value: semanticsValue,
            excludeSemantics: true,
            onTap: done ? null : onIncrement,
            child: Material(
              color: done
                  ? success.withValues(alpha: 0.12)
                  : SolatifyColors.accentSoft(context),
              shape: RoundedRectangleBorder(
                borderRadius: SolatifyRadius.compactCard,
                side: BorderSide(color: color.withValues(alpha: 0.45)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: done ? null : onIncrement,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  child: Padding(
                    padding: const EdgeInsets.all(SolatifySpacing.sm),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              done
                                  ? Icons.check_circle_rounded
                                  : Icons.touch_app_rounded,
                              color: color,
                              size: SolatifyIconSize.heroIcon,
                            ),
                            const SizedBox(width: SolatifySpacing.sm),
                            Expanded(
                              flex: 5,
                              child: Text(
                                hint,
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                  fontSize: SolatifyType.body,
                                ),
                              ),
                            ),
                            // Large text: shrink the count instead of
                            // pushing the row past the card edge.
                            Flexible(
                              flex: 3,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: AnimatedSwitcher(
                                    duration: SolatifyMotion.of(
                                      context,
                                      SolatifyMotion.fast,
                                    ),
                                    transitionBuilder: (child, animation) =>
                                        ScaleTransition(
                                          scale: Tween<double>(
                                            begin: 0.85,
                                            end: 1,
                                          ).animate(animation),
                                          child: FadeTransition(
                                            opacity: animation,
                                            child: child,
                                          ),
                                        ),
                                    child: Text(
                                      '$count / $target',
                                      key: ValueKey<int>(count),
                                      style: TextStyle(
                                        color: SolatifyColors.text(context),
                                        fontWeight: FontWeight.w800,
                                        fontSize: SolatifyType.heroTitle,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: SolatifySpacing.xs),
                        _AnimatedProgressBar(
                          value: count / target,
                          color: color,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: SolatifySpacing.xs),
        IconButton(
          tooltip: l.isEnglish ? 'Reset counter' : 'Reset hitungan',
          constraints: const BoxConstraints(
            minWidth: SolatifyTapTarget.min,
            minHeight: SolatifyTapTarget.min,
          ),
          onPressed: count == 0 ? null : onReset,
          icon: const Icon(Icons.restart_alt_rounded),
        ),
      ],
    );
  }
}

class _AnimatedProgressBar extends StatelessWidget {
  const _AnimatedProgressBar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: value.clamp(0, 1).toDouble()),
        duration: SolatifyMotion.of(context, SolatifyMotion.medium),
        curve: SolatifyMotion.curve,
        builder: (context, animated, _) => ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: animated,
            minHeight: 6,
            color: color,
            backgroundColor: SolatifyColors.raisedSurface(context),
          ),
        ),
      ),
    );
  }
}
