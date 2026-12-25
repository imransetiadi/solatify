import 'dart:async';

import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// Says why a surah is in Indonesian for a reader in English: the copy inside
/// the app has no English, which comes from the server once.
class MissingEnglishNote extends StatefulWidget {
  const MissingEnglishNote({
    super.key,
    required this.fetching,
    required this.onAppear,
    required this.onTryAgain,
  });

  /// Whether the English may still come.
  final bool fetching;

  /// Called just before the note takes its place on a page that is there
  /// already.
  final VoidCallback onAppear;
  final VoidCallback onTryAgain;

  @override
  State<MissingEnglishNote> createState() => _MissingEnglishNoteState();
}

class _MissingEnglishNoteState extends State<MissingEnglishNote> {
  /// Most surahs come sooner; the note would only flash by and move the page.
  static const _patience = Duration(seconds: 1);

  Timer? _timer;
  late bool _shown = !widget.fetching;

  @override
  void initState() {
    super.initState();
    if (!_shown) {
      _timer = Timer(_patience, () {
        widget.onAppear();
        setState(() => _shown = true);
      });
    }
  }

  @override
  void didUpdateWidget(MissingEnglishNote old) {
    super.didUpdateWidget(old);
    if (!widget.fetching) {
      _timer?.cancel();
      _shown = true;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final side = ResponsiveLayout.pagePadding(context).horizontal / 2;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, SolatifySpacing.sm, side, 0),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                widget.fetching ? l.gettingEnglish : l.englishNotLoaded,
                style: TextStyle(
                  color: SolatifyColors.muted(context),
                  fontSize: SolatifyType.caption,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (!widget.fetching) ...[
            const SizedBox(width: SolatifySpacing.sm),
            TextButton(
              onPressed: () {
                SolatifyHaptics.light();
                widget.onTryAgain();
              },
              child: Text(l.retry),
            ),
          ],
        ],
      ),
    );
  }
}
