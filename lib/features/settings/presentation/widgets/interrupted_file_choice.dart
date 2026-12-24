import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/features/settings/presentation/providers/backup_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';

/// Goes on with a backup or a restore when Android ended the app while the
/// user chose the file. They confirmed it before, so it is not asked again.
///
/// On a phone with little memory this may happen every time. The choice used
/// to be lost without a word, so a backup could never be restored there.
class InterruptedFileChoice extends ConsumerStatefulWidget {
  const InterruptedFileChoice({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<InterruptedFileChoice> createState() =>
      _InterruptedFileChoiceState();
}

class _InterruptedFileChoiceState extends ConsumerState<InterruptedFileChoice> {
  @override
  void initState() {
    super.initState();
    // The messages need a page.
    WidgetsBinding.instance.addPostFrameCallback((_) => _goOn());
  }

  Future<void> _goOn() async {
    final Object? answer;
    try {
      answer = await ref.read(lateFileAnswerProvider)();
    } on PlatformException catch (error) {
      if (!mounted) return;
      if (error.code == 'not_written') {
        final text = await backupFailureText(AppLocalizations.of(context));
        if (mounted) _say(text);
      } else {
        await _restore(() => throw error);
      }
      return;
    }
    if (!mounted) return;
    if (answer is Uint8List) {
      final contents = answer;
      await _restore(() async => utf8.decode(contents));
    } else if (answer == true) {
      await ref.read(backupProvider.notifier).noteKept();
      if (mounted) _say(AppLocalizations.of(context).backupDone);
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _restore(FileOpener open) async {
    final isSetup = !ref.read(settingsProvider).onboardingCompleted;
    final isRestored = await restoreChosenBackup(context, ref, open: open);
    if (!mounted || !isRestored || !isSetup) return;
    if (!ref.read(settingsProvider).onboardingCompleted) return;
    await allowRestoredAdhan(ref);
    goRouter.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
