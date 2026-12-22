import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Quiet button under the prayers to mark [date] as a day of menstruation or
/// postnatal bleeding. Only there for those who turned it on in Settings.
class TrackerExcusedButton extends ConsumerWidget {
  const TrackerExcusedButton({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TextButton.icon(
      onPressed: () => _choose(context, ref),
      icon: const Icon(Icons.spa_outlined, size: SolatifyIconSize.inline),
      label: Text(AppLocalizations.of(context).excusedDayMark),
    );
  }

  void _choose(BuildContext context, WidgetRef ref) {
    SolatifyHaptics.selection();
    final notifier = ref.read(excusedDaysProvider.notifier);
    final label = trackerIsSameDay(date, DateTime.now())
        ? null
        : _shortDate(date);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final l = AppLocalizations.of(context);
        Widget option(IconData icon, String title, {required bool ongoing}) =>
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: SolatifyColors.accent(context)),
              title: Text(title),
              onTap: () {
                SolatifyHaptics.selection();
                Navigator.of(context).pop();
                unawaited(notifier.start(date, ongoing: ongoing));
              },
            );
        return TrackerSheetFrame(
          title: l.excusedDayMark,
          subtitle: l.excusedDaySheetNote,
          children: [
            option(
              Icons.date_range_outlined,
              l.excusedFrom(label),
              ongoing: true,
            ),
            option(Icons.today_outlined, l.excusedOnly(label), ongoing: false),
          ],
        );
      },
    );
  }
}

/// Says that [date] is not counted, and lets the user end the period or take
/// the mark off again.
class TrackerExcusedNotice extends ConsumerWidget {
  const TrackerExcusedNotice({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final days = ref.watch(excusedDaysProvider);
    final notifier = ref.read(excusedDaysProvider.notifier);
    final isOngoing = days.isPartOfOngoing(date);

    void change(Future<void> action, String message) {
      SolatifyHaptics.selection();
      unawaited(action);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            persist: false,
            action: SnackBarAction(
              label: l.undo,
              onPressed: () => notifier.save(days),
            ),
          ),
        );
    }

    return Container(
      width: double.infinity,
      padding: SolatifySpacing.compactCard,
      decoration: BoxDecoration(
        color: SolatifyColors.raisedSurface(context),
        borderRadius: SolatifyRadius.compactCard,
        border: Border.all(color: SolatifyColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isOngoing
                ? l.excusedSince(_shortDate(days.firstDayOf(date)))
                : l.excusedSingleDay,
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.caption + 1,
              height: 1.4,
            ),
          ),
          const SizedBox(height: SolatifySpacing.xs),
          Wrap(
            spacing: SolatifySpacing.xs,
            runSpacing: SolatifySpacing.xs,
            children: [
              if (isOngoing)
                OutlinedButton(
                  onPressed: () =>
                      change(notifier.finishOn(date), l.excusedFinished),
                  child: Text(l.excusedLastDay),
                ),
              TextButton(
                onPressed: () =>
                    change(notifier.remove(date), l.excusedRemoved),
                child: Text(l.excusedRemove),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _shortDate(DateTime date) => '${date.day}/${date.month}';
