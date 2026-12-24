import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Asks after how long the recitation should end and pops that time, or
/// [Duration.zero] to take the timer away.
class SleepTimerDialog extends StatefulWidget {
  const SleepTimerDialog({super.key, required this.stopsIn});

  /// What the running timer says, see `QuranAudioState.stopsIn`.
  final int? stopsIn;

  static const commonMinutes = [15, 30, 60];
  static const maxMinutes = 600;

  @override
  State<SleepTimerDialog> createState() => _SleepTimerDialogState();
}

class _SleepTimerDialogState extends State<SleepTimerDialog>
    with KeepsTexts<SleepTimerDialog> {
  @override
  String get keptName => 'sleep timer';

  @override
  List<TextEditingController> get keptFields => [_controller];

  final _controller = TextEditingController(text: '30');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _minutes {
    final minutes = int.tryParse(_controller.text);
    if (minutes == null || minutes < 1) return null;
    return minutes > SleepTimerDialog.maxMinutes ? null : minutes;
  }

  void _submit() {
    final minutes = _minutes;
    if (minutes != null) Navigator.of(context).pop(Duration(minutes: minutes));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final stopsIn = widget.stopsIn;
    return AlertDialog(
      // Next to a keyboard there may be less room than the field needs.
      scrollable: true,
      semanticLabel: l.sleepTimer,
      title: Text(l.sleepTimer),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stopsIn == null
                ? l.sleepTimerNote
                : '${l.sleepTimerNote} ${l.sleepTimerNow(stopsIn)}',
          ),
          const SizedBox(height: SolatifySpacing.md),
          Wrap(
            spacing: 8,
            children: [
              for (final minutes in SleepTimerDialog.commonMinutes)
                ChoiceChip(
                  label: Text('$minutes'),
                  tooltip: '$minutes ${l.minutes}',
                  selected: _minutes == minutes,
                  onSelected: (_) =>
                      setState(() => _controller.text = '$minutes'),
                ),
            ],
          ),
          const SizedBox(height: SolatifySpacing.sm),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.go,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            decoration: InputDecoration(
              labelText: l.sleepTimerMinutes,
              helperText: '1–${SleepTimerDialog.maxMinutes}',
            ),
            // What stands there is replaced by what is typed.
            onTap: () => _controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: _controller.text.length,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        if (stopsIn == null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          )
        else
          TextButton(
            onPressed: () => Navigator.of(context).pop(Duration.zero),
            child: Text(l.sleepTimerOff),
          ),
        FilledButton(
          onPressed: _minutes == null ? null : _submit,
          child: Text(l.sleepTimerStart),
        ),
      ],
    );
  }
}
