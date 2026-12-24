import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/recitation_size.dart';
import 'package:solatify/features/quran/presentation/recitation_provider.dart';

/// The recitations on the phone, with the space they take, to delete them.
class KeptRecitationsCard extends ConsumerStatefulWidget {
  const KeptRecitationsCard({
    super.key,
    required this.surahs,
    required this.isOpen,
    required this.onOpenSurah,
  });

  final List<Surah> surahs;

  /// Whether the list is unfolded at first.
  final bool isOpen;
  final void Function(int surah) onOpenSurah;

  @override
  ConsumerState<KeptRecitationsCard> createState() =>
      _KeptRecitationsCardState();
}

class _KeptRecitationsCardState extends ConsumerState<KeptRecitationsCard> {
  late bool _isOpen = widget.isOpen;

  AppLocalizations get _l => AppLocalizations.of(context);

  String _size(int bytes) => megabytes(bytes, _l.locale.languageCode);

  Future<void> _delete(Surah surah) async {
    SolatifyHaptics.selection();
    final isSure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        semanticLabel: _l.deleteRecitationQuestion(surah.name),
        title: Text(_l.deleteRecitationQuestion(surah.name)),
        content: Text(_l.deleteRecitationNote),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(_l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(_l.deleteRecitation),
          ),
        ],
      ),
    );
    if (isSure != true || !mounted) return;
    await ref.read(recitationsProvider.notifier).delete(surah.number);
  }

  @override
  Widget build(BuildContext context) {
    final recitations = ref.watch(recitationsProvider);
    final kept = [
      for (final surah in widget.surahs)
        if (recitations.bySurah.containsKey(surah.number)) surah,
    ];
    final text = SolatifyColors.text(context);
    final muted = SolatifyColors.muted(context);

    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _isOpen,
            child: InkWell(
              borderRadius: SolatifyRadius.compactCard,
              onTap: () {
                SolatifyHaptics.selection();
                setState(() => _isOpen = !_isOpen);
              },
              child: Padding(
                padding: const EdgeInsets.all(SolatifySpacing.md),
                child: Row(
                  children: [
                    Icon(
                      Icons.headphones_outlined,
                      color: SolatifyColors.accent(context),
                      size: SolatifyIconSize.heroIcon,
                    ),
                    const SizedBox(width: SolatifySpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _l.recitationsOnPhone,
                            style: TextStyle(
                              color: text,
                              fontSize: SolatifyType.cardTitle,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_l.surahCount(kept.length)} · '
                            '${_size(recitations.bytes)}',
                            style: TextStyle(
                              color: muted,
                              fontSize: SolatifyType.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _isOpen
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_isOpen)
            for (final surah in kept)
              _row(surah, recitations.bySurah[surah.number]!),
          if (_isOpen) const SizedBox(height: SolatifySpacing.xs),
        ],
      ),
    );
  }

  Widget _row(Surah surah, SurahRecitation recitation) {
    final isWhole = recitation.status == RecitationStatus.kept;
    final about = [
      if (!isWhole) _l.versesKept(recitation.verses, surah.numberOfVerses),
      if (recitation.bytes > 0) _size(recitation.bytes),
    ].join(' · ');

    return Row(
      key: ValueKey('kept-recitation-${surah.number}'),
      children: [
        Expanded(
          child: Semantics(
            button: true,
            child: InkWell(
              onTap: () => widget.onOpenSurah(surah.number),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  SolatifySpacing.md,
                  SolatifySpacing.xs,
                  SolatifySpacing.xs,
                  SolatifySpacing.xs,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        surah.name,
                        style: TextStyle(
                          color: SolatifyColors.text(context),
                          fontSize: SolatifyType.body,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        about,
                        style: TextStyle(
                          color: SolatifyColors.muted(context),
                          fontSize: SolatifyType.caption,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: _l.deleteRecitationOf(surah.name),
          onPressed: () => _delete(surah),
          icon: Icon(
            Icons.delete_outline_rounded,
            color: SolatifyColors.muted(context),
          ),
        ),
        const SizedBox(width: SolatifySpacing.xs),
      ],
    );
  }
}
