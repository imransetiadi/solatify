import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_tally_provider.dart';

/// Free counter for any dhikr. Nearly the whole page is one button, so it can
/// be used without looking; the phone vibrates harder at the goal.
class DhikrTallyView extends ConsumerWidget {
  const DhikrTallyView({super.key, required this.showUndo});

  final void Function({required String message, required VoidCallback onUndo})
  showUndo;

  void _count(WidgetRef ref) {
    ref.read(dhikrTallyProvider.notifier).add();
    if (ref.read(dhikrTallyProvider).roundCompleted) {
      SolatifyHaptics.success();
    } else {
      SolatifyHaptics.selection();
    }
  }

  void _reset(WidgetRef ref, AppLocalizations l) {
    // The page may be closed by the time "Undo" is pressed.
    final notifier = ref.read(dhikrTallyProvider.notifier);
    final previous = ref.read(dhikrTallyProvider).count;
    SolatifyHaptics.light();
    notifier.setCount(0);
    showUndo(
      message: l.tallyWasReset,
      onUndo: () => notifier.setCount(previous),
    );
  }

  Future<void> _askGoal(BuildContext context, WidgetRef ref, int goal) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(goal: goal),
    );
    if (chosen == null || !context.mounted) return;
    ref.read(dhikrTallyProvider.notifier).setGoal(chosen);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tally = ref.watch(dhikrTallyProvider);
    final notifier = ref.read(dhikrTallyProvider.notifier);
    final ownGoal =
        tally.goal > 0 && !DhikrTally.commonGoals.contains(tally.goal);

    Widget goalChip(String label, {required bool selected, VoidCallback? tap}) {
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          SolatifyHaptics.selection();
          tap?.call();
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        restorationId: 'tally',
        padding: ResponsiveLayout.pagePadding(context).copyWith(top: 16),
        child: ConstrainedBox(
          // Fills the page; on a phone on its side the page scrolls.
          constraints: BoxConstraints(
            // Half of a split screen may leave less than the padding.
            minHeight: max(
              0,
              constraints.maxHeight -
                  16 -
                  ResponsiveLayout.pagePadding(context).bottom,
            ),
          ),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l.tallyGoal,
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontSize: SolatifyType.cardTitle,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: SolatifySpacing.xs),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final goal in DhikrTally.commonGoals)
                      goalChip(
                        '$goal',
                        selected: tally.goal == goal,
                        tap: () => notifier.setGoal(goal),
                      ),
                    goalChip(
                      l.tallyNoGoal,
                      selected: tally.goal == 0,
                      tap: () => notifier.setGoal(0),
                    ),
                    goalChip(
                      ownGoal ? l.tallyOwnGoalOf(tally.goal) : l.tallyOwnGoal,
                      selected: ownGoal,
                      tap: () => _askGoal(context, ref, tally.goal),
                    ),
                  ],
                ),
                const SizedBox(height: SolatifySpacing.sm),
                Expanded(
                  child: _TallyButton(tally: tally, onTap: () => _count(ref)),
                ),
                const SizedBox(height: SolatifySpacing.sm),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: SolatifySpacing.sm,
                  children: [
                    TextButton.icon(
                      onPressed: tally.count == 0
                          ? null
                          : () {
                              SolatifyHaptics.light();
                              notifier.takeBack();
                            },
                      icon: const Icon(Icons.exposure_minus_1_rounded),
                      label: Text(l.tallyTakeBack),
                    ),
                    TextButton.icon(
                      onPressed: tally.count == 0 ? null : () => _reset(ref, l),
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: Text(l.tallyReset),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TallyButton extends StatelessWidget {
  const _TallyButton({required this.tally, required this.onTap});

  final DhikrTally tally;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final reached = tally.goalReached;
    final color = reached
        ? SolatifyColors.success(context)
        : SolatifyColors.accent(context);
    final below = tally.goal == 0
        ? l.tapToCount
        : reached
        ? l.tallyGoalReached(tally.goal)
        : l.tallyOf(tally.goal);

    return Semantics(
      button: true,
      liveRegion: true,
      label: l.tallyCount,
      value: tally.goal == 0 ? '${tally.count}' : '${tally.count} $below',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: reached
            ? SolatifyColors.success(context).withValues(alpha: 0.12)
            : SolatifyColors.accentSoft(context),
        shape: RoundedRectangleBorder(
          borderRadius: SolatifyRadius.card,
          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: SolatifySpacing.card,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // The number gives way on a short screen, so that the
                // buttons below stay in sight. It is positioned because the
                // page would otherwise ask for its full height.
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 56,
                      maxHeight: 108,
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${tally.count}',
                              style: TextStyle(
                                color: SolatifyColors.text(context),
                                fontSize: 96,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: SolatifySpacing.xs),
                Text(
                  below,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: SolatifyType.sectionTitle,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (tally.goal > 0) ...[
                  const SizedBox(height: SolatifySpacing.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: tally.progress,
                      minHeight: 8,
                      color: color,
                      backgroundColor: SolatifyColors.raisedSurface(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({required this.goal});

  final int goal;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> with KeepsTexts<_GoalDialog> {
  @override
  String get keptName => 'tally goal';

  @override
  List<TextEditingController> get keptFields => [_controller];

  late final _controller =
      TextEditingController(text: widget.goal == 0 ? '' : '${widget.goal}')
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.goal == 0 ? 0 : '${widget.goal}'.length,
        );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// An empty field or 0 changes nothing: there is an own choice for no goal.
  void _submit() {
    final goal = int.tryParse(_controller.text) ?? 0;
    Navigator.of(context).pop(goal == 0 ? null : goal);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      // Next to a keyboard there may be less room than the field needs.
      scrollable: true,
      semanticLabel: l.tallyGoal,
      title: Text(l.tallyGoal),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter('${DhikrTally.maxGoal}'.length),
        ],
        decoration: InputDecoration(labelText: l.tallyGoalField),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l.save)),
      ],
    );
  }
}
