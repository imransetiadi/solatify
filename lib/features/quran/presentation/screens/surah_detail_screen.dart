import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:solatify/core/navigation/kept_texts.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/features/quran/presentation/quran_error_message.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/arabic_size_slider.dart';
import 'package:solatify/core/widgets/action_message.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/share_text_button.dart';
import 'package:solatify/core/widgets/sheet_name.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/quran/domain/basmalah.dart';
import 'package:solatify/features/quran/domain/juz.dart';
import 'package:solatify/features/quran/domain/sajdah.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/widgets/missing_english_note.dart';
import 'package:solatify/features/quran/presentation/widgets/sajdah_label.dart';
import 'package:solatify/features/quran/presentation/widgets/repeat_verses_dialog.dart';
import 'package:solatify/features/quran/presentation/widgets/sleep_timer_dialog.dart';

/// Comfortable reading column width for verses on tablets/desktop.
const double _readingMaxWidth = 720;

class SurahDetailScreen extends ConsumerStatefulWidget {
  const SurahDetailScreen({
    super.key,
    required this.surahId,
    this.initialScrollVerse,
  });
  final int surahId;
  final int? initialScrollVerse;

  @override
  ConsumerState<SurahDetailScreen> createState() => _SurahDetailScreenState();
}

typedef _Recitation = ({
  int? surah,
  int? verse,
  bool isPlaying,
  bool isLoading,
});

class _SurahDetailScreenState extends ConsumerState<SurahDetailScreen>
    with RestorationMixin {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _verseKeys = {};

  /// Where the text of each verse begins, below the row with its buttons.
  final Map<int, GlobalKey> _textKeys = {};
  GlobalKey _listKey = GlobalKey();
  final _panelKey = GlobalKey();

  /// The verse the list is laid out from, see [build].
  late int _startVerse = widget.initialScrollVerse ?? 1;
  late final ValueNotifier<int> _currentVerse = ValueNotifier(_startVerse);

  /// Where the recitation begins when it is started from the top bar.
  late final ValueNotifier<int> _reciteFrom = ValueNotifier(_startVerse);
  bool _progressUpdateScheduled = false;

  /// The verse being read, or null, for when Android ends the app meanwhile.
  final RestorableIntN _keptVerse = RestorableIntN(null);

  @override
  String get restorationId => 'surah';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_keptVerse, 'verse');
    final verse = _keptVerse.value;
    if (verse == null) return;
    _startVerse = verse;
    _currentVerse.value = verse;
    _reciteFrom.value = verse;
  }

  /// The recited verse the list goes to after the next frame, see
  /// [_followRecitation].
  int? _followTarget;

  /// The width the verses are laid out for, and what was read before it
  /// changed, see [_keepLine].
  double? _width;
  ({int verse, double top, double? read})? _line;

  /// Started, but nothing is heard yet.
  bool _isAboutToRecite = false;

  /// It is a new recitation: the verse is heard from its first word. One that
  /// is resumed goes on where it was paused.
  bool _isNewRecitation = false;

  /// Room below the last verse for the audio panel, which covers that part
  /// of the list while a recitation is loaded.
  static const double _audioPanelSpace = 170;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scheduleProgressUpdate);
    _currentVerse.addListener(() => _keptVerse.value = _currentVerse.value);
  }

  Color get _textColor => SolatifyColors.text(context);
  Color get _accentColor => AppTheme.readableAccent(context);
  Color get _redAccent => SolatifyColors.accent(context);
  Color get _textSecondary => SolatifyColors.muted(context);
  Color get _dividerColor => SolatifyColors.border(context);

  /// Foreground for solid [_accentColor] fills (secondary in light mode,
  /// tertiary in dark mode — see [AppTheme.readableAccent]).
  Color get _onReadableAccent {
    final scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.onTertiary
        : scheme.onSecondary;
  }

  AppLocalizations get _l => AppLocalizations.of(context);

  @override
  void dispose() {
    _scrollController.dispose();
    _currentVerse.dispose();
    _reciteFrom.dispose();
    _keptVerse.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width;
    if (_width != null && _width != width) _keepLine();
    _width = width;
  }

  /// Starts a new list at [verse].
  void _goToVerse(int verse) {
    setState(() {
      _startVerse = verse;
      _listKey = GlobalKey();
      _verseKeys.clear();
      _textKeys.clear();
    });
    _currentVerse.value = verse;
    _reciteFrom.value = verse;
  }

  Future<void> _askForVerse(int totalVerses) async {
    SolatifyHaptics.selection();
    final verse = await showDialog<int>(
      context: context,
      builder: (_) => _GoToVerseDialog(totalVerses: totalVerses),
    );
    if (verse != null && mounted) _goToVerse(verse);
  }

  /// Suggests the part that is repeated already, or else the verse that is
  /// recited or being read.
  Future<void> _askToRepeat(Surah surah) async {
    final total = surah.verses!.length;
    final audio = ref.read(quranAudioProvider);
    final isLoaded = audio.playingSurah == surah.number;
    final verse =
        ((isLoaded ? audio.playingVerse : null) ?? _currentVerse.value).clamp(
          1,
          total,
        );
    final range = await showDialog<VerseRange>(
      context: context,
      builder: (_) => RepeatVersesDialog(
        initial:
            (isLoaded ? audio.repeating : null) ?? (first: verse, last: verse),
        totalVerses: total,
      ),
    );
    if (range == null || !mounted) return;
    SolatifyHaptics.selection();
    await ref.read(quranAudioProvider.notifier).repeatVerses(surah, range);
  }

  /// The timer is for whoever listens, so it lets the recitation play too.
  Future<void> _askForSleepTimer(Surah surah) async {
    final notifier = ref.read(quranAudioProvider.notifier);
    final time = await showDialog<Duration>(
      context: context,
      builder: (_) =>
          SleepTimerDialog(stopsIn: ref.read(quranAudioProvider).stopsIn),
    );
    if (time == null || !mounted) return;
    SolatifyHaptics.selection();
    if (time == Duration.zero) return notifier.setSleepTimer(null);
    await notifier.setSleepTimer(time);
    if (!mounted) return;
    final audio = ref.read(quranAudioProvider);
    if (!audio.isActive) {
      await notifier.playSurahSequentially(surah, from: _reciteFrom.value);
    } else if (!audio.isPlaying) {
      await notifier.resume();
    }
  }

  /// The list has moved to its new place only after the frame.
  void _scheduleProgressUpdate() {
    if (_progressUpdateScheduled) return;
    _progressUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _progressUpdateScheduled = false;
      if (mounted) _updateReadingProgress();
    });
  }

  /// The verse being read is the last one that starts in the upper part of
  /// the list, or the last verse of all once its end is in view.
  void _updateReadingProgress() {
    final list = _listKey.currentContext?.findRenderObject();
    if (list is! RenderBox || !list.hasSize || _verseKeys.isEmpty) return;
    final top = list.localToGlobal(Offset.zero).dy;
    final readingLine = top + list.size.height / 4;
    final lastVerse = _verseKeys.length;

    int? current;
    var reciteFrom = 1;
    var seesFirst = false;
    for (final MapEntry(key: verse, value: key) in _verseKeys.entries) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) continue;
      final start = box.localToGlobal(Offset.zero).dy;
      if (verse == 1 && start >= top) seesFirst = true;
      if (start <= readingLine && verse > reciteFrom) reciteFrom = verse;
      final endIsInView =
          verse == lastVerse &&
          start + box.size.height <= top + list.size.height;
      if ((start <= readingLine || endIsInView) && verse > (current ?? 0)) {
        current = verse;
      }
    }
    if (current != null) _currentVerse.value = current;
    // Not the last verse of a short surah that can be seen whole.
    _reciteFrom.value = seesFirst ? 1 : reciteFrom;
  }

  /// The height of [list] that the audio panel leaves free. On a phone on its
  /// side that is little, but more than [_audioPanelSpace] would leave.
  double _freeHeightOf(RenderBox list) {
    final panel = _panelKey.currentContext?.findRenderObject();
    if (panel is! RenderBox || !panel.hasSize) {
      return list.size.height - _audioPanelSpace;
    }
    return panel.localToGlobal(Offset.zero, ancestor: list).dy -
        SolatifySpacing.sm;
  }

  /// Where [verse] and its text are, measured from the top of the list, and
  /// the height of the list that the audio panel leaves free. Null when the
  /// verse is not laid out.
  ({double top, double text, double bottom, double height})? _placeOf(
    int verse,
  ) {
    final list = _listKey.currentContext?.findRenderObject();
    final box = _verseKeys[verse]?.currentContext?.findRenderObject();
    final text = _textKeys[verse]?.currentContext?.findRenderObject();
    if (list is! RenderBox || !list.hasSize) return null;
    if (box is! RenderBox || !box.hasSize) return null;
    if (text is! RenderBox || !text.hasSize) return null;
    final top = box.localToGlobal(Offset.zero, ancestor: list).dy;
    return (
      top: top,
      text: text.localToGlobal(Offset.zero, ancestor: list).dy,
      bottom: top + box.size.height,
      height: _freeHeightOf(list),
    );
  }

  bool _isOnScreen(int verse) {
    final place = _placeOf(verse);
    return place != null && place.bottom > 0 && place.top < place.height;
  }

  /// Keeps the recited verse on the screen for people who read along.
  ///
  /// Whoever has scrolled away from it is left alone until they start or
  /// resume the recitation. The list moves only when it is heard: without
  /// internet nobody loses their place for nothing.
  void _followRecitation(_Recitation? before, _Recitation now) {
    final verse = now.verse;
    if (now.surah != widget.surahId || verse == null) {
      _isAboutToRecite = false;
      _isNewRecitation = false;
      if (now.surah == widget.surahId + 1 &&
          before?.surah == widget.surahId &&
          _readsAlong(before?.verse)) {
        _openRecitedSurah();
      }
      return;
    }

    final sameSurah = before != null && before.surah == now.surah;
    if (!sameSurah || (now.isPlaying && !before.isPlaying)) {
      _isAboutToRecite = true;
    }
    if (!sameSurah) _isNewRecitation = true;
    final started = _isAboutToRecite && now.isPlaying && !now.isLoading;
    final fromFirstWord = _isNewRecitation;
    if (started) _isAboutToRecite = _isNewRecitation = false;
    final previous = before?.verse;
    final movedOn = sameSurah && previous != null && previous != verse;
    if (!started && !(movedOn && _readsAlong(previous))) return;
    // Resumed while reading further down in a long verse.
    if (!movedOn &&
        !fromFirstWord &&
        _isOnScreen(verse) &&
        _placeOf(verse)!.top < 0) {
      return;
    }

    final alreadyScheduled = _followTarget != null;
    _followTarget = verse;
    if (alreadyScheduled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _followTarget;
      _followTarget = null;
      if (mounted && target != null) _showVerse(target);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Whether [verse], the one recited until now, is before the reader's eyes.
  bool _readsAlong(int? verse) =>
      // No frame since the last verse: the app is in the background.
      _followTarget != null ||
      (verse != null && _isOnScreen(verse) && !_isDragging);

  /// The recitation went on with the next surah. In the background there is no
  /// frame, and by the next one it may be several surahs further.
  void _openRecitedSurah() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      final audio = ref.read(quranAudioProvider);
      final surah = audio.playingSurah;
      if (surah == null || surah == widget.surahId) return;
      context.pushReplacement(
        AppRoutes.quranSurah(surah, scrollTo: audio.playingVerse),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The full surah takes the place of the copy inside the app. Its verses are
  /// higher, but what is read stays where it is on the screen.
  ///
  /// The list itself moves when the note above it comes or goes. Nobody has
  /// read on yet while it is still where it was opened: it then moves along,
  /// or the note would hide its beginning.
  void _keepPlace() {
    if (!_scrollController.hasClients) return;
    // Nobody reads while the list moves, and this would stop it.
    if (_scrollController.position.isScrollingNotifier.value) return;
    // The first verse that begins in sight, or a long one that fills the list.
    int? verse;
    var top = double.infinity;
    for (final candidate in _verseKeys.keys) {
      final place = _placeOf(candidate);
      if (place == null || place.bottom <= 0) continue;
      final better = place.top < 0
          ? verse == null || (top < 0 && place.top > top)
          : top < 0 || place.top < top;
      if (!better) continue;
      verse = candidate;
      top = place.top;
    }
    if (verse == null) return;
    final anchor = verse;
    final opened = _scrollController.offset == 0;
    final listTop = _listTop;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final place = _placeOf(anchor);
      if (place == null) return;
      final moved = place.top - top + (opened ? 0 : _listTop - listTop);
      if (moved != 0) {
        _scrollController.jumpTo(_scrollController.offset + moved);
      }
    });
  }

  /// Turning the phone makes the lines longer or shorter, and with them all
  /// that is above what is being read. The verse at the top of the list goes
  /// back to where it was, as far into its text as before.
  void _keepLine() {
    final audio = ref.read(quranAudioProvider);
    final recited = audio.playingSurah == widget.surahId
        ? audio.playingVerse
        : null;
    final heard = recited == null ? null : _placeOf(recited);
    if (heard != null && heard.text >= 0 && _readsAlong(recited)) {
      _afterLayout(() => _showVerse(recited!));
      return;
    }
    // While a window is being resized the list is still on its way back.
    if (_line != null) return;
    _line = _lineAtTop();
    if (_line != null) _afterLayout(_putLineBack);
  }

  /// The verse that is cut off by the top of the list, and the share of its
  /// text that is above it: null as long as all of the text is in sight.
  ({int verse, double top, double? read})? _lineAtTop() {
    for (final verse in _verseKeys.keys) {
      final place = _placeOf(verse);
      if (place == null || place.top > 0 || place.bottom <= 0) continue;
      return (
        verse: verse,
        top: place.top,
        read: place.text < 0 ? -place.text / (place.bottom - place.text) : null,
      );
    }
    return null;
  }

  void _putLineBack() {
    final line = _line;
    if (line == null || !_scrollController.hasClients) {
      _line = null;
      return;
    }
    final (:verse, :top, :read) = line;
    final place = _placeOf(verse);
    if (place == null) {
      _goToVerse(verse);
    } else {
      final moved = read == null
          ? place.top - top
          : place.text + read * (place.bottom - place.text);
      final position = _scrollController.position;
      final target = (position.pixels + moved).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((target - position.pixels).abs() < 0.5) {
        _line = null;
        return;
      }
      position.jumpTo(target);
    }
    // Once more when the list has moved.
    _afterLayout(_putLineBack);
  }

  void _afterLayout(VoidCallback action) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) action();
      });

  double get _listTop {
    final list = _listKey.currentContext?.findRenderObject() as RenderBox?;
    return list?.localToGlobal(Offset.zero).dy ?? 0;
  }

  bool get _isDragging =>
      _scrollController.hasClients &&
      _scrollController.position.userScrollDirection != ScrollDirection.idle;

  /// Brings [verse] to the top of the list unless all of it can be seen.
  ///
  /// On a phone on its side the row with its buttons would leave room for half
  /// a line. There its text is at the top, and the buttons are just above.
  void _showVerse(int verse) {
    final isShort = ResponsiveLayout.isShort(context);
    final place = _placeOf(verse);
    if (place == null) {
      _goToVerse(verse);
      if (isShort) _afterLayout(() => _showVerse(verse));
      return;
    }
    if (place.top >= 0 && place.bottom <= place.height) return;
    final fits = place.bottom - place.top <= place.height;
    _scrollTo(isShort && !fits ? _textKeys[verse] : _verseKeys[verse]);
  }

  void _scrollTo(GlobalKey? key) {
    final target = key?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: SolatifyMotion.of(context, SolatifyMotion.medium),
      curve: SolatifyMotion.curve,
    );
  }

  void _toggleSurahPlayback(Surah surah, QuranAudioState audioState) {
    SolatifyHaptics.selection();
    final notifier = ref.read(quranAudioProvider.notifier);
    if (audioState.playingSurah == surah.number && audioState.isPlaying) {
      notifier.pause();
    } else if (audioState.playingSurah == surah.number) {
      notifier.resume();
    } else {
      notifier.playSurahSequentially(surah, from: _reciteFrom.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surahAsync = ref.watch(surahDetailProvider(widget.surahId));
    ref.listen(surahDetailProvider(widget.surahId), (before, now) {
      if ((before?.hasValue ?? false) && now.hasValue) _keepPlace();
    });
    // Position ticks five times a second while playing; only rebuild
    // the screen when what it shows changes. The panel's progress bar
    // watches the position on its own (_AudioProgressBar).
    final audioView = ref.watch(
      quranAudioProvider.select(
        (s) => (
          surah: s.playingSurah,
          name: s.playingSurahName,
          verse: s.playingVerse,
          isPlaying: s.isPlaying,
          isLoading: s.isLoading,
          failures: s.failureCount,
          repeating: s.repeating,
          stopsIn: s.stopsIn,
        ),
      ),
    );
    ref.listen<_Recitation>(
      quranAudioProvider.select(
        (s) => (
          surah: s.playingSurah,
          verse: s.playingVerse,
          isPlaying: s.isPlaying,
          isLoading: s.isLoading,
        ),
      ),
      _followRecitation,
    );
    final audioState = QuranAudioState(
      playingSurah: audioView.surah,
      playingSurahName: audioView.name,
      playingVerse: audioView.verse,
      isPlaying: audioView.isPlaying,
      isLoading: audioView.isLoading,
      failureCount: audioView.failures,
      repeating: audioView.repeating,
      stopsIn: audioView.stopsIn,
    );
    final readerPreferences = ref.watch(quranReaderPreferencesProvider);
    final bookmarksState = ref.watch(quranBookmarksProvider);

    // Audio failures are reported by QuranMiniPlayer, which stays mounted
    // under this route, so the message also shows on other tabs.

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: readerPreferences.focusMode ? 48 : null,
        title: surahAsync.when(
          loading: () => Text(_l.isEnglish ? 'Loading...' : 'Memuat...'),
          error: (_, _) => const Text('Al-Qur\'an'),
          data: (surah) {
            final isPlayingThisSurah = audioState.playingSurah == surah.number;
            final verseNumber = audioState.playingVerse;
            final String status;
            if (audioState.isLoading) {
              status = _l.isEnglish ? 'Loading audio...' : 'Memuat audio...';
            } else if (audioState.isPlaying) {
              status = _l.isEnglish
                  ? 'Playing verse $verseNumber'
                  : 'Memutar ayat $verseNumber';
            } else {
              status = _l.isEnglish ? 'Paused' : 'Dijeda';
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  surah.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: SolatifyType.pageTitle - 1,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (!readerPreferences.focusMode && isPlayingThisSurah)
                  Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: SolatifyType.eyebrow,
                      color: _textSecondary,
                    ),
                  ),
              ],
            );
          },
        ),
        actions: [
          IconButton(
            icon: const ExcludeSemantics(
              child: Text(
                'Aa',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ),
            tooltip: _l.isEnglish ? 'Reading display' : 'Tampilan baca',
            onPressed: () {
              SolatifyHaptics.selection();
              _showReaderControls(context);
            },
          ),
          surahAsync.when(
            loading: () => const SizedBox(),
            error: (_, _) => const SizedBox(),
            data: (surah) => _buildPlayAllButton(
              surah,
              audioState,
              readerPreferences.focusMode,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            surahAsync.when(
              loading: () => SolatifyStateView.loading(
                title: _l.isEnglish ? 'Loading surah' : 'Memuat Surah',
                description: _l.isEnglish
                    ? 'Preparing the verses and translation.'
                    : 'Menyiapkan ayat dan terjemahan Al-Qur\'an.',
              ),
              error: (err, stack) => Center(
                child: SingleChildScrollView(
                  padding: ResponsiveLayout.pagePadding(
                    context,
                  ).copyWith(top: SolatifySpacing.lg),
                  child: SolatifyStateView.error(
                    title: _l.isEnglish
                        ? 'Failed to load surah'
                        : 'Gagal memuat Surah',
                    description: quranErrorMessage(
                      err,
                      isEnglish: _l.isEnglish,
                    ),
                    actionLabel: _l.isEnglish ? 'Try again' : 'Coba Lagi',
                    onAction: () {
                      SolatifyHaptics.light();
                      ref.invalidate(surahDetailProvider(widget.surahId));
                    },
                  ),
                ),
              ),
              data: (surah) {
                final verses = surah.verses ?? [];
                for (final verse in verses) {
                  _verseKeys.putIfAbsent(verse.number, () => GlobalKey());
                  _textKeys.putIfAbsent(verse.number, () => GlobalKey());
                }

                if (verses.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      padding: ResponsiveLayout.pagePadding(
                        context,
                      ).copyWith(top: SolatifySpacing.lg),
                      child: SolatifyStateView.empty(
                        icon: Icons.menu_book_outlined,
                        title: _l.isEnglish
                            ? 'No verses available'
                            : 'Ayat belum tersedia',
                        description: _l.isEnglish
                            ? 'Check your connection and try again.'
                            : 'Periksa koneksimu lalu coba lagi.',
                        actionLabel: _l.isEnglish ? 'Try again' : 'Coba Lagi',
                        onAction: () {
                          SolatifyHaptics.light();
                          ref.invalidate(surahDetailProvider(widget.surahId));
                        },
                      ),
                    ),
                  );
                }

                final horizontal =
                    ResponsiveLayout.pagePadding(context).horizontal / 2;

                Widget buildItem(int index) {
                  if (index == 0) {
                    return readerPreferences.focusMode
                        ? const SizedBox(height: 8)
                        : _buildSurahHeaderBanner(surah);
                  }
                  if (index > verses.length) return _buildBundledAttribution();

                  final verse = verses[index - 1];
                  final juz = juzStartingAt(surah.number, verse.number);
                  final item = _buildVerseItem(
                    surah: surah,
                    verse: verse,
                    bookmarksState: bookmarksState,
                    isBookmarked: ref
                        .read(quranBookmarksProvider.notifier)
                        .isBookmarked(surah.number, verse.number),
                    isCurrentlyPlaying:
                        audioState.playingSurah == surah.number &&
                        audioState.playingVerse == verse.number,
                    audioState: audioState,
                    preferences: readerPreferences,
                  );
                  if (juz == null) return item;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [_buildJuzLabel(juz), item],
                  );
                }

                final itemCount = verses.length + 1 + (surah.bundled ? 1 : 0);
                // Verses differ a lot in height, so there is no offset to
                // scroll to for a verse that is not built yet. The list
                // starts at it instead, with the earlier ones laid out
                // upwards. A link to a verse past the end (an old bookmark,
                // a mistyped link) opens at the last one.
                final target = _startVerse.clamp(1, verses.length);
                final firstIndex = target == 1 ? 0 : target;
                final topPadding = readerPreferences.focusMode
                    ? SolatifySpacing.sm
                    : SolatifySpacing.lg;
                const startKey = ValueKey('quran-first-verse');

                return ResponsiveCenter(
                  maxWidth: _readingMaxWidth,
                  child: Column(
                    children: [
                      ValueListenableBuilder<int>(
                        valueListenable: _currentVerse,
                        builder: (context, verse, _) => _buildReadingProgress(
                          verse.clamp(1, verses.length),
                          verses.length,
                        ),
                      ),
                      if (_l.isEnglish &&
                          readerPreferences.showTranslation &&
                          verses.every((v) => v.translationEn.isEmpty))
                        MissingEnglishNote(
                          fetching: surah.fetching,
                          onAppear: _keepPlace,
                          onTryAgain: () => ref.invalidate(
                            surahDetailProvider(widget.surahId),
                          ),
                        ),
                      Expanded(
                        child: CustomScrollView(
                          key: _listKey,
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          center: startKey,
                          slivers: [
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontal,
                                firstIndex == 0 ? 0 : topPadding,
                                horizontal,
                                0,
                              ),
                              sliver: SliverList.builder(
                                itemCount: firstIndex,
                                itemBuilder: (context, index) =>
                                    buildItem(firstIndex - 1 - index),
                              ),
                            ),
                            SliverPadding(
                              key: startKey,
                              padding: EdgeInsets.fromLTRB(
                                horizontal,
                                firstIndex == 0
                                    ? topPadding
                                    : SolatifySpacing.xs,
                                horizontal,
                                audioState.playingSurah != null
                                    ? _audioPanelSpace
                                    : 80,
                              ),
                              sliver: SliverList.builder(
                                itemCount: itemCount - firstIndex,
                                itemBuilder: (context, index) =>
                                    buildItem(firstIndex + index),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Floating Audio player at bottom (respects safe area)
            if (audioState.playingSurah != null)
              Positioned(
                left: 0,
                right: 0,
                bottom:
                    MediaQuery.of(context).viewInsets.bottom +
                    (ResponsiveLayout.isShort(context)
                        ? SolatifySpacing.xs
                        : SolatifySpacing.lg),
                child: ResponsiveCenter(
                  maxWidth: _readingMaxWidth,
                  child: Padding(
                    key: _panelKey,
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          ResponsiveLayout.pagePadding(context).horizontal / 2,
                    ),
                    child: _buildAudioPlayerPanel(
                      audioState,
                      surahAsync.valueOrNull,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayAllButton(
    Surah surah,
    QuranAudioState audioState,
    bool focusMode,
  ) {
    final isThisSurah = audioState.playingSurah == surah.number;
    final isPlaying = isThisSurah && audioState.isPlaying;
    final isLoading = isThisSurah && audioState.isLoading;
    final color = focusMode ? _textSecondary : _redAccent;

    String tooltip(int from) {
      if (isPlaying) {
        return _l.isEnglish ? 'Pause recitation' : 'Jeda murotal';
      }
      if (isLoading) {
        return _l.isEnglish ? 'Loading audio' : 'Memuat audio';
      }
      if (isThisSurah) {
        return _l.isEnglish ? 'Resume recitation' : 'Lanjutkan murotal';
      }
      if (from > 1) return _l.reciteFrom(from);
      return _l.isEnglish
          ? 'Play all verses (${surah.numberOfVerses} verses)'
          : 'Putar Semua Ayat (${surah.numberOfVerses} Ayat)';
    }

    return ValueListenableBuilder<int>(
      valueListenable: _reciteFrom,
      builder: (context, from, icon) => IconButton(
        tooltip: tooltip(from),
        onPressed: () => _toggleSurahPlayback(surah, audioState),
        icon: icon!,
      ),
      child: AnimatedSwitcher(
        transitionBuilder: SolatifyMotion.fade,
        duration: SolatifyMotion.of(context, SolatifyMotion.fast),
        child: isLoading
            ? SizedBox(
                key: const ValueKey('loading'),
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: color,
                ),
              )
            : Icon(
                isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                key: ValueKey(isPlaying),
                color: color,
                size: 28,
              ),
      ),
    );
  }

  String get _bundledSource =>
      _l.isEnglish ? BundledQuran.attributionEn : BundledQuran.attributionId;

  /// Tanzil's terms require its source to be clearly indicated.
  Widget _buildBundledAttribution() {
    return Padding(
      padding: const EdgeInsets.only(top: SolatifySpacing.lg),
      child: Text(
        '$_bundledSource '
        '${_l.isEnglish ? 'Offline copy.' : 'Salinan offline.'}',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: _textSecondary,
          fontSize: SolatifyType.eyebrow,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildSurahHeaderBanner(Surah surah) {
    // Fatihah and Tawbah have none on top. The bundled text brings its own,
    // written in front of verse 1.
    final String? basmalah;
    if (surah.bundled) {
      basmalah = BundledQuran.splitBasmalah(
        surah.number,
        surah.verses?.firstOrNull?.arabic ?? '',
      ).basmalah;
    } else {
      basmalah = opensWithBasmalah(surah.number)
          ? 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ'
          : null;
    }
    final versesLabel = _l.isEnglish
        ? '${surah.numberOfVerses} VERSES'
        : '${surah.numberOfVerses} AYAT';

    return Container(
      margin: const EdgeInsets.only(bottom: SolatifySpacing.xl),
      child: GlassContainer(
        borderColor: _redAccent.withValues(alpha: 0.32),
        padding: const EdgeInsets.symmetric(
          vertical: SolatifySpacing.xl,
          horizontal: SolatifySpacing.lg,
        ),
        child: Column(
          children: [
            Semantics(
              header: true,
              child: Text(
                surah.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textColor,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (surah.translation.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                surah.localizedTranslation(isEnglish: _l.isEnglish),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: SolatifyType.body,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: SolatifySpacing.md),
            ExcludeSemantics(
              child: Container(
                width: 80,
                height: 2,
                color: _redAccent.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: SolatifySpacing.md),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: SolatifySpacing.sm,
              runSpacing: 4,
              children: [
                if (surah.revelation.isNotEmpty) ...[
                  Text(
                    surah.revelation.toUpperCase(),
                    style: TextStyle(
                      color: _textSecondary,
                      fontSize: SolatifyType.eyebrow,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Icon(
                    Icons.fiber_manual_record,
                    size: 5,
                    color: SolatifyColors.subtle(context),
                  ),
                ],
                Text(
                  versesLabel,
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: SolatifyType.eyebrow,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
            if (basmalah != null) ...[
              const SizedBox(height: SolatifySpacing.xl),
              Text(
                basmalah,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                locale: const Locale('ar'),
                style: TextStyle(
                  fontFamily: arabicFontFamily,
                  color: _textColor,
                  fontSize: 26,
                  height: 1.8,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildReadingProgress(int currentVerse, int totalVerses) {
    final fraction = totalVerses <= 0
        ? 0.0
        : (currentVerse / totalVerses).clamp(0.0, 1.0);
    final title = _l.isEnglish ? 'Surah progress' : 'Progress Surah';
    final value = _l.isEnglish
        ? 'Verse $currentVerse / $totalVerses'
        : 'Ayat $currentVerse / $totalVerses';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        ResponsiveLayout.pagePadding(context).horizontal / 2,
        8,
        ResponsiveLayout.pagePadding(context).horizontal / 2,
        0,
      ),
      child: Semantics(
        label: '$title, $value',
        button: true,
        hint: _l.goToVerse,
        onTap: () => _askForVerse(totalVerses),
        container: true,
        child: ExcludeSemantics(
          child: GlassContainer(
            borderRadius: 18,
            onTap: () => _askForVerse(totalVerses),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_stories_outlined,
                      color: _accentColor,
                      size: SolatifyIconSize.inline,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: SolatifyType.caption,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      value,
                      style: TextStyle(
                        color: _textColor,
                        fontSize: SolatifyType.caption,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.unfold_more_rounded,
                      color: _accentColor,
                      size: SolatifyIconSize.inline,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: fraction),
                    duration: SolatifyMotion.of(context, SolatifyMotion.medium),
                    curve: SolatifyMotion.curve,
                    builder: (context, animated, _) => LinearProgressIndicator(
                      value: animated,
                      minHeight: 3,
                      backgroundColor: SolatifyColors.raisedSurface(context),
                      valueColor: AlwaysStoppedAnimation<Color>(_accentColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusPill({
    required IconData icon,
    required String label,
    required Color background,
    required Color foreground,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final style = DefaultTextStyle.of(context).style.merge(
          TextStyle(
            color: foreground,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        );
        // Beside four buttons a narrow phone has no room for the word.
        final word = TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final wordFits = word.width.ceil() + 32 <= constraints.maxWidth;
        word.dispose();
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: wordFits ? 8 : 6,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: wordFits ? 12 : 16,
                color: foreground,
                semanticLabel: wordFits ? null : label,
              ),
              if (wordFits) ...[
                const SizedBox(width: 4),
                Flexible(child: Text(label, maxLines: 1, style: style)),
              ],
            ],
          ),
        );
      },
    );
  }

  /// Shown above the verse that a juz begins with.
  Widget _buildJuzLabel(int juz) {
    final line = Expanded(child: Divider(color: _dividerColor));
    return Padding(
      padding: const EdgeInsets.only(bottom: SolatifySpacing.sm),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: SolatifySpacing.sm),
            child: Text(
              'Juz $juz',
              style: TextStyle(
                color: _accentColor,
                fontSize: SolatifyType.caption,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          line,
        ],
      ),
    );
  }

  Widget _buildVerseItem({
    required Surah surah,
    required Verse verse,
    required QuranBookmarksState bookmarksState,
    required bool isBookmarked,
    required bool isCurrentlyPlaying,
    required QuranAudioState audioState,
    required QuranReaderPreferences preferences,
  }) {
    final isLastRead =
        bookmarksState.lastReadSurah == surah.number &&
        bookmarksState.lastReadVerse == verse.number;
    final isVerseLoading = isCurrentlyPlaying && audioState.isLoading;
    final isVersePlaying = isCurrentlyPlaying && audioState.isPlaying;
    final arabic = surah.bundled && verse.number == 1
        ? BundledQuran.splitBasmalah(surah.number, verse.arabic).verse
        : verse.arabic;
    final verseLabel = _l.isEnglish
        ? 'Verse ${verse.number}'
        : 'Ayat ${verse.number}';

    final String playTooltip;
    if (isVersePlaying) {
      playTooltip = _l.isEnglish ? 'Pause verse' : 'Jeda ayat';
    } else if (isCurrentlyPlaying && !isVerseLoading) {
      playTooltip = _l.isEnglish ? 'Resume verse' : 'Lanjutkan ayat';
    } else {
      playTooltip = _l.isEnglish ? 'Play verse' : 'Putar Ayat';
    }

    return AnimatedContainer(
      key: _verseKeys[verse.number],
      duration: SolatifyMotion.of(context, SolatifyMotion.medium),
      curve: SolatifyMotion.curve,
      margin: const EdgeInsets.only(bottom: SolatifySpacing.lg),
      padding: const EdgeInsets.fromLTRB(
        SolatifySpacing.xs,
        SolatifySpacing.xs,
        SolatifySpacing.xs,
        0,
      ),
      decoration: BoxDecoration(
        color: isCurrentlyPlaying
            ? SolatifyColors.accentSoft(context)
            : Colors.transparent,
        borderRadius: SolatifyRadius.compactCard,
        border: Border.all(
          color: isCurrentlyPlaying
              ? SolatifyColors.borderStrong(context)
              : Colors.transparent,
          width: isCurrentlyPlaying ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Verse Index Header & Buttons Row
          Container(
            padding: const EdgeInsets.fromLTRB(10, 2, 2, 2),
            decoration: BoxDecoration(
              color: isLastRead
                  ? SolatifyColors.labelLayer(context, _accentColor)
                  : SolatifyColors.raisedSurface(context),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isLastRead
                    ? _accentColor.withValues(alpha: 0.3)
                    : SolatifyColors.border(context),
              ),
            ),
            child: _NarrowButtons(
              child: Row(
                children: [
                  // Verse Number Badge
                  Semantics(
                    label: verseLabel,
                    child: ExcludeSemantics(
                      child: Container(
                        width: 34,
                        height: 34,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isLastRead
                              ? _accentColor
                              : SolatifyColors.accentSoft(context),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isLastRead
                                ? _accentColor
                                : _redAccent.withValues(alpha: 0.45),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            verse.number.toString(),
                            style: TextStyle(
                              color: isLastRead
                                  ? _onReadableAccent
                                  : _textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: SolatifyType.caption,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (isLastRead)
                          _statusPill(
                            icon: Icons.bookmark_rounded,
                            label: _l.isEnglish ? 'LAST READ' : 'TERAKHIR BACA',
                            background: _accentColor,
                            foreground: _onReadableAccent,
                          ),
                        if (isCurrentlyPlaying)
                          _statusPill(
                            icon: isVerseLoading
                                ? Icons.hourglass_top_rounded
                                : isVersePlaying
                                ? Icons.graphic_eq_rounded
                                : Icons.pause_rounded,
                            label: isVerseLoading
                                ? (_l.isEnglish ? 'LOADING' : 'MEMUAT')
                                : isVersePlaying
                                ? (_l.isEnglish ? 'PLAYING' : 'DIPUTAR')
                                : (_l.isEnglish ? 'PAUSED' : 'DIJEDA'),
                            background: _redAccent,
                            foreground: SolatifyColors.onAccent(context),
                          ),
                      ],
                    ),
                  ),

                  // Play Audio
                  IconButton(
                    tooltip: playTooltip,
                    icon: isVerseLoading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _redAccent,
                            ),
                          )
                        : Icon(
                            isVersePlaying
                                ? Icons.pause_circle_outline
                                : Icons.play_arrow_outlined,
                            color: isCurrentlyPlaying
                                ? _redAccent
                                : _textSecondary,
                            size: 22,
                          ),
                    onPressed: verse.audioUrl.isEmpty
                        ? null
                        : () async {
                            SolatifyHaptics.selection();
                            final notifier = ref.read(
                              quranAudioProvider.notifier,
                            );
                            if (isVersePlaying) {
                              await notifier.pause();
                            } else if (isCurrentlyPlaying) {
                              await notifier.resume();
                            } else if (!await notifier.seekToVerse(
                              surah.number,
                              verse.number,
                            )) {
                              // Nothing of this surah is loaded: play just
                              // this verse.
                              await notifier.playVerse(
                                surahNumber: surah.number,
                                surahName: surah.name,
                                verseNumber: verse.number,
                                audioUrl: verse.audioUrl,
                              );
                            }
                          },
                  ),

                  // Last Read button
                  IconButton(
                    isSelected: isLastRead,
                    icon: Icon(
                      isLastRead ? Icons.bookmark : Icons.bookmark_border,
                      color: _accentColor,
                      size: 22,
                    ),
                    tooltip: _l.isEnglish
                        ? 'Mark as last read'
                        : 'Tandai Terakhir Baca',
                    onPressed: () {
                      SolatifyHaptics.success();
                      final notifier = ref.read(
                        quranBookmarksProvider.notifier,
                      );
                      notifier.setLastRead(
                        surah.number,
                        verse.number,
                        surah.name,
                      );
                      showActionMessage(
                        context,
                        message: _l.isEnglish
                            ? 'Last read set to Surah ${surah.name}, verse ${verse.number}'
                            : 'Terakhir baca ditandai ke Surah ${surah.name} [Ayat ${verse.number}]',
                        actionLabel: _l.undo,
                        onAction: isLastRead
                            ? null
                            : () => notifier.restoreLastRead(bookmarksState),
                      );
                    },
                  ),

                  // Save Bookmark
                  IconButton(
                    isSelected: isBookmarked,
                    icon: Icon(
                      isBookmarked ? Icons.star : Icons.star_border,
                      color: isBookmarked ? _redAccent : _textSecondary,
                      size: 22,
                    ),
                    tooltip: isBookmarked
                        ? (_l.isEnglish
                              ? 'Remove saved verse'
                              : 'Hapus dari simpanan')
                        : (_l.isEnglish ? 'Save verse' : 'Simpan Ayat'),
                    onPressed: () {
                      SolatifyHaptics.light();
                      ref
                          .read(quranBookmarksProvider.notifier)
                          .toggleBookmark(surah.number, verse.number);
                    },
                  ),

                  // What is on the screen, and where it is from.
                  ShareTextButton(
                    tooltip: _l.shareVerse,
                    color: _textSecondary,
                    text: [
                      arabic,
                      if (preferences.showTransliteration) verse.latin,
                      if (preferences.showTranslation)
                        verse.localizedTranslation(isEnglish: _l.isEnglish),
                      [
                        _l.verseSource(surah.name, verse.number),
                        if (surah.bundled) _bundledSource,
                      ].join('\n'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: SolatifySpacing.lg),

          // Arabic text: right-to-left, generous line height for diacritics.
          Padding(
            key: _textKeys[verse.number],
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              arabic,
              textAlign: TextAlign.start,
              textDirection: TextDirection.rtl,
              locale: const Locale('ar'),
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _textColor,
                fontSize: preferences.arabicFontSize,
                height: 2.0,
              ),
            ),
          ),
          if (sajdahVerses.contains((surah: surah.number, verse: verse.number)))
            const SajdahLabel(),
          const SizedBox(height: SolatifySpacing.md),

          if (preferences.showTransliteration && verse.latin.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                verse.latin,
                textAlign: TextAlign.left,
                style: TextStyle(
                  color: _accentColor,
                  fontSize: SolatifyType.body,
                  fontStyle: FontStyle.italic,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: SolatifySpacing.sm),
          ],

          if (preferences.showTranslation) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                verse.localizedTranslation(isEnglish: _l.isEnglish),
                textAlign: TextAlign.left,
                style: TextStyle(
                  color: _textColor.withValues(alpha: 0.88),
                  fontSize: SolatifyType.body + 1,
                  height: 1.6,
                ),
              ),
            ),
            const SizedBox(height: SolatifySpacing.lg),
          ],
          if (!isCurrentlyPlaying) Divider(color: _dividerColor, height: 1),
          if (isCurrentlyPlaying) const SizedBox(height: SolatifySpacing.xs),
        ],
      ),
    );
  }

  void _showReaderControls(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final preferences = ref.watch(quranReaderPreferencesProvider);
            final notifier = ref.read(quranReaderPreferencesProvider.notifier);
            final l = AppLocalizations.of(context);
            final isEnglish = l.isEnglish;
            final title = isEnglish
                ? 'Qur\'an Reading Display'
                : 'Tampilan Baca Qur\'an';
            // The copy inside the app has the Arabic and the Indonesian
            // translation only.
            final surah = ref
                .watch(surahDetailProvider(widget.surahId))
                .valueOrNull;
            final verses = surah?.verses ?? const <Verse>[];
            final withoutLatin =
                verses.isNotEmpty && verses.every((v) => v.latin.isEmpty);
            final withoutEnglish =
                isEnglish &&
                verses.isNotEmpty &&
                verses.every((v) => v.translationEn.isEmpty);
            return SheetName(
              name: title,
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: ResponsiveCenter(
                    maxWidth: 560,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: TextStyle(
                              color: _textColor,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: SolatifySpacing.lg),
                        ArabicSizeSlider(
                          size: preferences.arabicFontSize,
                          min: quranReaderMinArabicFontSize,
                          max: quranReaderMaxArabicFontSize,
                          onChanged: notifier.updateArabicFontSize,
                        ),
                        const SizedBox(height: SolatifySpacing.sm),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            isEnglish
                                ? 'Show transliteration'
                                : 'Tampilkan transliterasi',
                          ),
                          subtitle: withoutLatin
                              ? Text(l.noTransliterationOffline)
                              : null,
                          value: preferences.showTransliteration,
                          onChanged: (value) {
                            SolatifyHaptics.light();
                            notifier.updateShowTransliteration(value);
                          },
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            isEnglish
                                ? 'Show translation'
                                : 'Tampilkan terjemahan',
                          ),
                          subtitle: withoutEnglish
                              ? Text(l.noEnglishOffline)
                              : null,
                          value: preferences.showTranslation,
                          onChanged: (value) {
                            SolatifyHaptics.light();
                            notifier.updateShowTranslation(value);
                          },
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(isEnglish ? 'Focus mode' : 'Mode fokus'),
                          subtitle: Text(
                            isEnglish
                                ? 'Compact header and reading area.'
                                : 'Ringkas header dan area baca.',
                          ),
                          value: preferences.focusMode,
                          onChanged: (value) {
                            SolatifyHaptics.light();
                            notifier.updateFocusMode(value);
                          },
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(l.nextSurah),
                          subtitle: Text(l.nextSurahNote),
                          value: preferences.goesOnWithNextSurah,
                          onChanged: (value) {
                            SolatifyHaptics.light();
                            notifier.updateGoesOnWithNextSurah(value);
                          },
                        ),
                        if (surah?.verses?.isNotEmpty ?? false)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_l.repeatVerses),
                            subtitle: Text(_l.repeatVersesNote),
                            trailing: Icon(
                              Icons.repeat_rounded,
                              color: _redAccent,
                            ),
                            onTap: () {
                              SolatifyHaptics.selection();
                              Navigator.of(sheetContext).pop();
                              _askToRepeat(surah!);
                            },
                          ),
                        if (surah?.verses?.isNotEmpty ?? false)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_l.sleepTimer),
                            subtitle: Text(_l.sleepTimerNote),
                            trailing: Icon(
                              Icons.bedtime_outlined,
                              color: _redAccent,
                            ),
                            onTap: () {
                              SolatifyHaptics.selection();
                              Navigator.of(sheetContext).pop();
                              _askForSleepTimer(surah!);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAudioPlayerPanel(QuranAudioState state, Surah? loadedSurah) {
    final isPlaying = state.isPlaying;
    final isLoading = state.isLoading;
    final playingSurah = state.playingSurah;
    final surahLabel = loadedSurah != null && loadedSurah.number == playingSurah
        ? loadedSurah.name
        : state.playingSurahName ?? '$playingSurah';
    final repeating = state.repeating;
    final stopsIn = state.stopsIn;
    final extras = [
      if (repeating != null) _l.repeating(repeating),
      if (stopsIn != null) _l.stopsIn(stopsIn),
    ];
    final verseLabel = _l.isEnglish
        ? 'Verse ${state.playingVerse}'
        : 'Ayat ${state.playingVerse}';
    final String status;
    if (isLoading) {
      status = _l.isEnglish ? 'Loading audio' : 'Memuat audio';
    } else if (isPlaying) {
      status = _l.isEnglish ? 'Playing' : 'Memutar';
    } else {
      status = _l.isEnglish ? 'Paused' : 'Dijeda';
    }
    // On a phone on its side every line of the verses above it counts.
    final isSlim = ResponsiveLayout.isShort(context);

    return GlassContainer(
      fillColor: SolatifyColors.softSurface(context),
      borderColor: SolatifyColors.borderStrong(context),
      borderRadius: SolatifyRadius.md,
      padding: isSlim
          ? const EdgeInsets.fromLTRB(14, 0, 6, 4)
          : const EdgeInsets.fromLTRB(14, 10, 6, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (!isSlim) ...[
                ExcludeSemantics(
                  child: Container(
                    width: SolatifyIconSize.cardBox,
                    height: SolatifyIconSize.cardBox,
                    decoration: BoxDecoration(
                      color: SolatifyColors.accentSoft(context),
                      borderRadius: SolatifyRadius.icon,
                    ),
                    child: Icon(
                      isPlaying ? Icons.graphic_eq_rounded : Icons.music_note,
                      color: _redAccent,
                      size: SolatifyIconSize.cardIcon,
                    ),
                  ),
                ),
                const SizedBox(width: SolatifySpacing.sm),
              ],
              Expanded(
                // Not a live region: a screen reader would speak at every new
                // verse, over the recitation.
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Surah $surahLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        // The button beside it says whether it plays.
                        extras.isEmpty
                            ? '$status · $verseLabel'
                            : [verseLabel, ...extras].join(' · '),
                        maxLines: extras.length > 1 ? 3 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: SolatifyType.eyebrow,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (isLoading)
                SizedBox(
                  width: SolatifyTapTarget.min + 4,
                  height: SolatifyTapTarget.min + 4,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _redAccent,
                        semanticsLabel: status,
                      ),
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: isPlaying
                      ? (_l.isEnglish ? 'Pause' : 'Jeda')
                      : (_l.isEnglish ? 'Resume' : 'Lanjutkan'),
                  icon: Icon(
                    isPlaying ? Icons.pause : Icons.play_arrow,
                    color: _redAccent,
                    size: 24,
                  ),
                  onPressed: () {
                    SolatifyHaptics.selection();
                    if (isPlaying) {
                      ref.read(quranAudioProvider.notifier).pause();
                    } else {
                      ref.read(quranAudioProvider.notifier).resume();
                    }
                  },
                ),
              IconButton(
                tooltip: _l.isEnglish ? 'Stop' : 'Hentikan',
                icon: Icon(Icons.stop, color: _textColor, size: 24),
                onPressed: () {
                  SolatifyHaptics.light();
                  ref.read(quranAudioProvider.notifier).stop();
                },
              ),
            ],
          ),
          if (!isSlim) const SizedBox(height: 8),

          // Progress bar
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: _AudioProgressBar(
                isLoading: isLoading,
                color: _accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// In a window that is narrower than any phone the four buttons of a verse
/// would not fit side by side: they stand closer there.
class _NarrowButtons extends StatelessWidget {
  const _NarrowButtons({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!ResponsiveLayout.isNarrow(context)) return child;
    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(30, SolatifyTapTarget.min),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ).merge(IconButtonTheme.of(context).style),
      ),
      child: child,
    );
  }
}

/// Progress through the playing verse. Kept separate so position updates
/// rebuild and paint only this bar, not the whole reader.
class _AudioProgressBar extends ConsumerWidget {
  const _AudioProgressBar({required this.isLoading, required this.color});

  final bool isLoading;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fraction = ref.watch(
      quranAudioProvider.select((s) {
        final total = s.totalDuration.inMilliseconds;
        if (total <= 0) return 0.0;
        return (s.progress.inMilliseconds / total).clamp(0.0, 1.0);
      }),
    );
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: LinearProgressIndicator(
          value: isLoading ? null : fraction,
          minHeight: 3,
          backgroundColor: SolatifyColors.raisedSurface(context),
          valueColor: AlwaysStoppedAnimation<Color>(color),
        ),
      ),
    );
  }
}

class _GoToVerseDialog extends StatefulWidget {
  const _GoToVerseDialog({required this.totalVerses});

  final int totalVerses;

  @override
  State<_GoToVerseDialog> createState() => _GoToVerseDialogState();
}

class _GoToVerseDialogState extends State<_GoToVerseDialog>
    with KeepsTexts<_GoToVerseDialog> {
  @override
  String get keptName => 'verse';

  @override
  List<TextEditingController> get keptFields => [_controller];

  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _verse {
    final verse = int.tryParse(_controller.text);
    return verse == null || verse < 1 || verse > widget.totalVerses
        ? null
        : verse;
  }

  void _submit() {
    final verse = _verse;
    if (verse != null) Navigator.of(context).pop(verse);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      // Next to a keyboard there may be less room than the field needs.
      scrollable: true,
      semanticLabel: l.goToVerse,
      title: Text(l.goToVerse),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.go,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        decoration: InputDecoration(
          labelText: l.verseNumber,
          helperText: '1–${widget.totalVerses}',
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: _verse == null ? null : _submit,
          child: Text(l.isEnglish ? 'Go' : 'Buka'),
        ),
      ],
    );
  }
}
