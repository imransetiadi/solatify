import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/tracker/domain/entities/fasting_log.dart';
import 'package:solatify/features/tracker/presentation/providers/fasting_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Fasts still to make up, all year round, and on Ramadan days whether the
/// day on screen was fasted.
class TrackerFastingCard extends ConsumerWidget {
  const TrackerFastingCard({
    super.key,
    required this.date,
    required this.ramadanDay,
  });

  final DateTime date;

  /// Day of Ramadan of [date], or null outside Ramadan.
  final int? ramadanDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final log = ref.watch(fastingProvider);
    final notifier = ref.read(fastingProvider.notifier);
    final ramadanDay = this.ramadanDay;
    final day = log.dayAt(date);

    void mark(bool fasted) {
      SolatifyHaptics.selection();
      // Tapping the chosen answer again clears it.
      notifier.setDay(
        date,
        day?.fasted == fasted ? null : FastDay(fasted: fasted),
      );
    }

    return GlassContainer(
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrackerCardHeader(
            icon: Icons.nightlight_outlined,
            title: ramadanDay == null ? l.owedFastsTitle : l.ramadanFastTitle,
            subtitle: ramadanDay == null
                ? l.owedFastsSubtitle
                : l.ramadanTitle(ramadanDay),
          ),
          if (ramadanDay != null) ...[
            const SizedBox(height: SolatifySpacing.sm),
            Wrap(
              spacing: SolatifySpacing.xs,
              runSpacing: SolatifySpacing.xs,
              children: [
                ChoiceChip(
                  label: Text(l.fasted),
                  selected: day?.fasted == true,
                  onSelected: (_) => mark(true),
                ),
                ChoiceChip(
                  label: Text(l.notFasted),
                  selected: day?.fasted == false,
                  onSelected: (_) => mark(false),
                ),
              ],
            ),
            if (day?.fasted == false) ...[
              const SizedBox(height: SolatifySpacing.sm),
              Text(l.missedFastReasonLabel, style: _captionStyle(context)),
              const SizedBox(height: SolatifySpacing.xs),
              Wrap(
                spacing: SolatifySpacing.xs,
                runSpacing: SolatifySpacing.xs,
                children: [
                  for (final reason in MissedFastReason.values)
                    ChoiceChip(
                      label: Text(l.missedFastReason(reason.name)),
                      selected: day?.reason == reason,
                      onSelected: (_) {
                        SolatifyHaptics.selection();
                        notifier.setDay(
                          date,
                          FastDay(
                            fasted: false,
                            reason: day?.reason == reason ? null : reason,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
            const Divider(height: SolatifySpacing.xl),
          ] else
            const SizedBox(height: SolatifySpacing.sm),
          Text(
            l.owedFasts(log.owed),
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.cardTitle,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: SolatifySpacing.xs),
          Wrap(
            spacing: SolatifySpacing.xs,
            runSpacing: SolatifySpacing.xs,
            children: [
              // Ramadan days are for that month's own fasts.
              if (ramadanDay == null && log.owed > 0)
                FilledButton.icon(
                  onPressed: () => _makeUpOne(context, ref, log.owed),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(l.madeUpOneFast),
                ),
              OutlinedButton(
                onPressed: () => _editOwed(context, ref, log.owed),
                child: Text(
                  l.setOwedFasts,
                  semanticsLabel: '${l.owedFastsTitle}: ${l.setOwedFasts}',
                ),
              ),
            ],
          ),
          if (ramadanDay != null) ...[
            const SizedBox(height: SolatifySpacing.xs),
            Text(l.owedFastsNote, style: _captionStyle(context)),
          ],
        ],
      ),
    );
  }

  TextStyle _captionStyle(BuildContext context) => TextStyle(
    color: SolatifyColors.muted(context),
    fontSize: SolatifyType.caption,
    height: 1.4,
  );

  void _makeUpOne(BuildContext context, WidgetRef ref, int owed) {
    final l = AppLocalizations.of(context);
    final notifier = ref.read(fastingProvider.notifier);
    SolatifyHaptics.success();
    notifier.setOwed(owed - 1);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.madeUpOneFastDone(owed - 1)),
          persist: false,
          action: SnackBarAction(
            label: l.undo,
            onPressed: () => notifier.setOwed(owed),
          ),
        ),
      );
  }

  Future<void> _editOwed(BuildContext context, WidgetRef ref, int owed) async {
    SolatifyHaptics.selection();
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _OwedFastsDialog(owed: owed),
    );
    if (value != null) await ref.read(fastingProvider.notifier).setOwed(value);
  }
}

class _OwedFastsDialog extends StatefulWidget {
  const _OwedFastsDialog({required this.owed});

  final int owed;

  @override
  State<_OwedFastsDialog> createState() => _OwedFastsDialogState();
}

class _OwedFastsDialogState extends State<_OwedFastsDialog>
    with KeepsTexts<_OwedFastsDialog> {
  @override
  String get keptName => 'owed fasts';

  @override
  List<TextEditingController> get keptFields => [_controller];

  late final _controller = TextEditingController(text: '${widget.owed}')
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: '${widget.owed}'.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() =>
      Navigator.of(context).pop(int.tryParse(_controller.text) ?? 0);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      // Next to a keyboard there may be less room than the field needs.
      scrollable: true,
      semanticLabel: l.setOwedFasts,
      title: Text(l.setOwedFasts),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        decoration: InputDecoration(labelText: l.owedFastsField),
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
