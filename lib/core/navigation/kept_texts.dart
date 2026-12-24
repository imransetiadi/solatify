import 'dart:convert';

import 'package:flutter/material.dart';

/// Holds what is typed in an open dialog, for when Android ends the app in the
/// background. Stands above the pages, because a dialog itself is not opened
/// again.
class KeptTexts extends StatefulWidget {
  const KeptTexts({super.key, required this.child});

  final Widget child;

  @override
  State<KeptTexts> createState() => _KeptTextsState();
}

class _KeptTextsState extends State<KeptTexts> with RestorationMixin {
  /// The day, the name of the dialog and its texts. There is only one: two
  /// dialogs are never typed in at the same time.
  final RestorableStringN _kept = RestorableStringN(null);

  @override
  String get restorationId => 'typed';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) =>
      registerForRestoration(_kept, 'typed');

  @override
  void dispose() {
    _kept.dispose();
    super.dispose();
  }

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  /// Of the dialog [name], if it was open when the app ended today.
  List<String>? _textsOf(String name) {
    final kept = _kept.value;
    if (kept == null) return null;
    final [day, of, ...texts] = (jsonDecode(kept) as List).cast<String>();
    return day == _today() && of == name ? texts : null;
  }

  void _keep(String name, List<String> texts) =>
      _kept.value = jsonEncode([_today(), name, ...texts]);

  void _forget() => _kept.value = null;

  @override
  Widget build(BuildContext context) => widget.child;
}

/// For the state of a dialog with text fields. Opened again after Android
/// ended the app, it has the text of before. Closing it forgets the text.
mixin KeepsTexts<T extends StatefulWidget> on State<T> {
  /// Another one for each dialog, and for each thing that it asks about.
  String get keptName;

  List<TextEditingController> get keptFields;

  /// After the texts of before were filled in.
  void onTextsFilledIn() {}

  _KeptTextsState? _keeper;
  bool _isFollowing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isFollowing) return;
    _isFollowing = true;
    // Not there in a test of the dialog alone.
    final keeper = context.findAncestorStateOfType<_KeptTextsState>();
    if (keeper == null) return;
    _keeper = keeper;
    final fields = keptFields;
    final texts = keeper._textsOf(keptName);
    if (texts != null && texts.length == fields.length) {
      for (final (index, field) in fields.indexed) {
        field.text = texts[index];
      }
      onTextsFilledIn();
    }
    for (final field in fields) {
      field.addListener(_keep);
    }
  }

  void _keep() =>
      _keeper?._keep(keptName, [for (final field in keptFields) field.text]);

  @override
  void dispose() {
    final keeper = _keeper;
    if (keeper != null && keeper.mounted) keeper._forget();
    super.dispose();
  }
}
