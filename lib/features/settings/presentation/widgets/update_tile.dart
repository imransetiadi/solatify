import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/sign_in_page.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/settings/data/newest_version.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:solatify/features/settings/presentation/widgets/version_tile.dart';
import 'package:url_launcher/url_launcher.dart';

/// Whether the user has to look for new versions: the APK is only for Android,
/// and a store updates what it installed.
final looksForUpdatesProvider = Provider<bool>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  final app = ref.watch(appDetailsProvider).valueOrNull;
  return app != null && !app.fromStore;
});

final newestVersionProvider = Provider<Future<String> Function()>(
  (ref) => fetchNewestVersion,
);

/// Asks the website for a newer version, only when tapped. Once there is one,
/// a tap opens the website.
class UpdateTile extends ConsumerStatefulWidget {
  const UpdateTile({super.key});

  @override
  ConsumerState<UpdateTile> createState() => _UpdateTileState();
}

class _UpdateTileState extends ConsumerState<UpdateTile> {
  bool _asking = false;

  /// What the website offers, once it answered.
  String? _offered;
  Object? _error;

  Future<void> _ask() async {
    SolatifyHaptics.selection();
    setState(() => _asking = true);
    String? offered;
    Object? error;
    try {
      offered = await ref.read(newestVersionProvider)();
    } catch (e) {
      debugPrint('The newest version is unknown: $e');
      error = e;
    }
    if (!mounted) return;
    setState(() {
      _asking = false;
      _offered = offered;
      _error = error;
    });
  }

  Future<void> _openDownload() async {
    SolatifyHaptics.selection();
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        downloadPage,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('Opening the website failed: $e');
    }
    if (opened) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l.openInBrowser(downloadPage.host))),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final own = ref.watch(appDetailsProvider).valueOrNull?.number ?? '';
    final offered = _offered;
    final isNewer = offered != null && isNewerVersion(offered, own: own);
    final error = _error;

    return Semantics(
      // The answer is read aloud.
      liveRegion: _asking || offered != null || error != null,
      child: SettingsTile(
        icon: Icons.system_update_rounded,
        title: isNewer && !_asking
            ? l.newerVersion(offered)
            : l.checkForNewerVersion,
        value: _asking
            ? l.checkingVersion
            : isNewer
            ? l.newerVersionNote
            : offered != null
            ? l.newestVersionInUse
            : error is SocketException
            ? l.versionCheckOffline
            : error != null && needsWifiSignIn(error)
            ? l.versionCheckSignIn
            : error != null
            ? l.versionCheckFailed
            : l.checkForNewerVersionNote,
        highlightValue: isNewer && !_asking,
        trailing: isNewer && !_asking
            ? ExcludeSemantics(
                child: Icon(
                  Icons.open_in_new_rounded,
                  color: SolatifyColors.subtle(context),
                  size: SolatifyIconSize.inline + 2,
                ),
              )
            : null,
        onTap: _asking ? () {} : (isNewer ? _openDownload : _ask),
      ),
    );
  }
}
