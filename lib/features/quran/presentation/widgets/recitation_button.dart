import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/recitation_size.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/recitation_provider.dart';

/// Keeps the recitation of [surah] on the phone: its size, then how far the
/// download is, then a sign that it is there.
class RecitationButton extends ConsumerWidget {
  const RecitationButton({super.key, required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final recitation = ref.watch(
      recitationsProvider.select((s) => s.bySurah[surah.number]),
    );
    final size = megabytes(
      recitationBytes(surah.number),
      l.locale.languageCode,
    );
    final verses = recitation?.verses ?? 0;
    final progress = '$verses/${surah.numberOfVerses}';
    final accent = SolatifyColors.accent(context);

    final (icon, text, spoken) = switch (recitation?.status) {
      null => (
        Icons.download_rounded,
        size,
        l.keepRecitation(surah.name, size),
      ),
      RecitationStatus.waiting => (
        null,
        l.recitationWaits,
        l.stopRecitation(surah.name, l.recitationWaits),
      ),
      RecitationStatus.downloading => (
        null,
        progress,
        l.stopRecitation(
          surah.name,
          l.versesKept(verses, surah.numberOfVerses),
        ),
      ),
      RecitationStatus.stopped => (
        Icons.download_rounded,
        progress,
        l.goOnWithRecitation(
          surah.name,
          l.versesKept(verses, surah.numberOfVerses),
        ),
      ),
      RecitationStatus.kept => (
        Icons.download_done_rounded,
        l.recitationKept,
        l.recitationIsKept(surah.name),
      ),
    };
    final isKept = recitation?.status == RecitationStatus.kept;

    final face = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: 60,
        minHeight: SolatifyTapTarget.min,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null)
            Icon(icon, size: SolatifyIconSize.heroIcon, color: accent)
          else
            SizedBox.square(
              dimension: SolatifyIconSize.heroIcon,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: verses / surah.numberOfVerses,
                    strokeWidth: 2.5,
                    color: accent,
                    backgroundColor: accent.withValues(alpha: 0.2),
                  ),
                  Icon(Icons.stop_rounded, size: 14, color: accent),
                ],
              ),
            ),
          const SizedBox(height: 2),
          Text(
            text,
            style: TextStyle(
              color: SolatifyColors.muted(context),
              fontSize: SolatifyType.eyebrow,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    if (isKept) {
      return Semantics(
        label: spoken,
        child: ExcludeSemantics(child: face),
      );
    }

    return Semantics(
      container: true,
      button: true,
      label: spoken,
      child: InkWell(
        borderRadius: SolatifyRadius.icon,
        onTap: () {
          SolatifyHaptics.selection();
          final recitations = ref.read(recitationsProvider.notifier);
          if (recitation?.isRunning ?? false) {
            recitations.stop(surah.number);
          } else {
            final surahs = ref.read(surahListProvider).valueOrNull;
            if (surahs != null) recitations.keep(surah, surahs);
          }
        },
        child: ExcludeSemantics(child: face),
      ),
    );
  }
}
