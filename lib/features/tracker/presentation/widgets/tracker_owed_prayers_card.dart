import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/action_message.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/tracker/domain/entities/owed_prayers.dart';
import 'package:solatify/features/tracker/presentation/providers/owed_prayers_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Missed prayers still to make up: one line until someone sets numbers,
/// then a row for each prayer that has some left.
class TrackerOwedPrayersCard extends ConsumerWidget {
  const TrackerOwedPrayersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final owed = ref.watch(owedPrayersProvider);
    void edit() => _edit(context, ref, owed);
    final change = Text(
      l.setOwedFasts,
      semanticsLabel: '${l.owedPrayersTitle}: ${l.setOwedFasts}',
    );

    return GlassContainer(
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrackerCardHeader(
            icon: Icons.history_rounded,
            title: l.owedPrayersTitle,
            subtitle: l.owedPrayersSubtitle,
          ),
          const SizedBox(height: SolatifySpacing.sm),
          Text(
            l.owedPrayers(owed.total),
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.cardTitle,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: SolatifySpacing.xs),
          for (final prayer in trackerPrayerKeys)
            if (owed.of(prayer) > 0)
              _OwedRow(
                label: l.prayerName(prayer),
                count: owed.of(prayer),
                onMadeUp: () => _makeUpOne(context, ref, prayer),
              ),
          // The rows have outlined buttons of their own.
          if (owed.total == 0)
            OutlinedButton(onPressed: edit, child: change)
          else
            TextButton(onPressed: edit, child: change),
        ],
      ),
    );
  }

  void _makeUpOne(BuildContext context, WidgetRef ref, String prayer) {
    final l = AppLocalizations.of(context);
    final notifier = ref.read(owedPrayersProvider.notifier);
    final before = ref.read(owedPrayersProvider).of(prayer);
    if (before == 0) return;
    void setCount(int count) =>
        notifier.set(notifier.current.withCount(prayer, count));

    SolatifyHaptics.success();
    setCount(before - 1);
    showActionMessage(
      context,
      message: l.madeUpOnePrayerDone(l.prayerName(prayer), before - 1),
      actionLabel: l.undo,
      onAction: () => setCount(before),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    OwedPrayers owed,
  ) async {
    SolatifyHaptics.selection();
    hideActionMessage(context);
    final notifier = ref.read(owedPrayersProvider.notifier);
    final updated = await showModalBottomSheet<OwedPrayers>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _OwedPrayersSheet(owed: owed),
    );
    if (updated != null) await notifier.set(updated);
  }
}

class _OwedRow extends StatelessWidget {
  const _OwedRow({
    required this.label,
    required this.count,
    required this.onMadeUp,
  });

  final String label;
  final int count;
  final VoidCallback onMadeUp;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: SolatifySpacing.xs),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: '$label  ',
                  children: [
                    TextSpan(
                      text: '$count',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                style: TextStyle(
                  color: SolatifyColors.text(context),
                  fontSize: SolatifyType.body,
                ),
              ),
            ),
            const SizedBox(width: SolatifySpacing.xs),
            ConstrainedBox(
              // In a narrow window its text takes two lines.
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.7),
              child: OutlinedButton.icon(
                onPressed: onMadeUp,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  l.madeUpOnePrayer,
                  semanticsLabel: '${l.madeUpOnePrayer}: $label',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A number for each prayer.
class _OwedPrayersSheet extends StatefulWidget {
  const _OwedPrayersSheet({required this.owed});

  final OwedPrayers owed;

  @override
  State<_OwedPrayersSheet> createState() => _OwedPrayersSheetState();
}

class _OwedPrayersSheetState extends State<_OwedPrayersSheet>
    with KeepsTexts<_OwedPrayersSheet> {
  @override
  String get keptName => 'owed prayers';

  @override
  List<TextEditingController> get keptFields => [..._controllers.values];

  late final Map<String, TextEditingController> _controllers = {
    for (final prayer in trackerPrayerKeys)
      prayer: TextEditingController(
        text: switch (widget.owed.of(prayer)) {
          0 => '',
          final count => '$count',
        },
      ),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    var owed = widget.owed;
    for (final MapEntry(:key, :value) in _controllers.entries) {
      owed = owed.withCount(key, int.tryParse(value.text) ?? 0);
    }
    Navigator.of(context).pop(owed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TrackerSheetFrame(
      title: l.owedPrayersTitle,
      subtitle: l.owedPrayersNote,
      children: [
        for (final prayer in trackerPrayerKeys) ...[
          TextField(
            controller: _controllers[prayer],
            autofocus: prayer == trackerPrayerKeys.first,
            keyboardType: TextInputType.number,
            textInputAction: prayer == trackerPrayerKeys.last
                ? TextInputAction.done
                : TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(5),
            ],
            decoration: InputDecoration(
              labelText: l.prayerName(prayer),
              hintText: '0',
            ),
            onSubmitted: prayer == trackerPrayerKeys.last
                ? (_) => _submit()
                : null,
          ),
          const SizedBox(height: SolatifySpacing.sm),
        ],
        SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: _submit, child: Text(l.save)),
        ),
      ],
    );
  }
}
