import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';

/// Asks which verses to repeat and pops them as a [VerseRange].
class RepeatVersesDialog extends StatefulWidget {
  const RepeatVersesDialog({
    super.key,
    required this.initial,
    required this.totalVerses,
  });

  final VerseRange initial;
  final int totalVerses;

  @override
  State<RepeatVersesDialog> createState() => _RepeatVersesDialogState();
}

class _RepeatVersesDialogState extends State<RepeatVersesDialog>
    with KeepsTexts<RepeatVersesDialog> {
  @override
  String get keptName => 'repeat verses';

  @override
  List<TextEditingController> get keptFields => [_first, _last];

  late final _first = TextEditingController(text: '${widget.initial.first}');
  late final _last = TextEditingController(text: '${widget.initial.last}');

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    super.dispose();
  }

  VerseRange? get _range {
    final first = int.tryParse(_first.text);
    final last = int.tryParse(_last.text);
    if (first == null || last == null) return null;
    if (first < 1 || last < first || last > widget.totalVerses) return null;
    return (first: first, last: last);
  }

  /// The part cannot end before it begins, so the end moves along.
  void _onFirstChanged() {
    final first = int.tryParse(_first.text);
    final last = int.tryParse(_last.text);
    if (first == null || first > widget.totalVerses) return;
    if (last == null || last < first) _last.text = '$first';
  }

  void _submit() {
    final range = _range;
    if (range != null) Navigator.of(context).pop(range);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final total = widget.totalVerses;
    // What the second number can be depends on the first one.
    final first = (int.tryParse(_first.text) ?? 1).clamp(1, total);
    return AlertDialog(
      // Next to a keyboard there may be less room than the fields need.
      scrollable: true,
      semanticLabel: l.repeatVerses,
      title: Text(l.repeatVerses),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.repeatVersesNote),
          const SizedBox(height: SolatifySpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  _first,
                  l.firstVerse,
                  range: '1–$total',
                  onChanged: _onFirstChanged,
                ),
              ),
              const SizedBox(width: SolatifySpacing.md),
              Expanded(
                child: _field(
                  _last,
                  l.lastVerse,
                  range: first == total ? '$total' : '$first–$total',
                  onSubmitted: _submit,
                ),
              ),
            ],
          ),
          const SizedBox(height: SolatifySpacing.xs),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => setState(() {
              _first.text = '1';
              _last.text = '$total';
            }),
            child: Text(l.wholeSurah),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _range == null ? null : _submit,
          child: Text(l.startRepeating),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required String range,
    VoidCallback? onChanged,
    VoidCallback? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.go,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      decoration: InputDecoration(labelText: label, helperText: range),
      // What stands there is replaced by what is typed.
      onTap: () => controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      ),
      onChanged: (_) => setState(() => onChanged?.call()),
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
    );
  }
}
