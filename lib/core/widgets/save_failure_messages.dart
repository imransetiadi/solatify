import 'dart:async';

import 'package:flutter/material.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/full_storage.dart';

/// Says on every page when a change could not be saved, and why.
class SaveFailureMessages extends StatefulWidget {
  const SaveFailureMessages({super.key, required this.child});

  final Widget child;

  @override
  State<SaveFailureMessages> createState() => _SaveFailureMessagesState();
}

class _SaveFailureMessagesState extends State<SaveFailureMessages> {
  late final StreamSubscription<Object> _failures;

  @override
  void initState() {
    super.initState();
    _failures = HiveService.saveFailures.listen(_show);
  }

  @override
  void dispose() {
    _failures.cancel();
    super.dispose();
  }

  void _show(Object error) {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    // Takes the place of a message that the change was made.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isStorageFull(error) ? l.changeHasNoRoom : l.changeNotSaved,
          ),
          duration: const Duration(seconds: 6),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
