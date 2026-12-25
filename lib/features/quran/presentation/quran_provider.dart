import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/quran/data/background_recitation.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_interruptions.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/data/quran_repository.dart';
import 'package:solatify/features/quran/domain/basmalah.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/surah_search.dart';
import 'package:solatify/features/quran/domain/verse_place.dart';

const double quranReaderMinArabicFontSize = 24;
const double quranReaderMaxArabicFontSize = 40;
const double quranReaderDefaultArabicFontSize = 30;
const String _quranReaderPreferencesKey = 'quran_reader_preferences';

final quranRepositoryProvider = Provider<QuranRepository>((ref) {
  return QuranRepository();
});

/// The 114 surahs, from the list inside the app: it is the same as the one of
/// the server.
final surahListProvider = FutureProvider<List<Surah>>(
  (ref) => BundledQuran().surahList(),
);

/// Holds the current search query text.
final surahSearchQueryProvider = StateProvider<String>((ref) => '');

/// The verse asked for by its place, such as "2:255", or null.
final versePlaceProvider = Provider<VersePlace?>((ref) {
  final surahs = ref.watch(surahListProvider).valueOrNull;
  final query = ref.watch(surahSearchQueryProvider);
  return surahs == null ? null : versePlaceIn(surahs, query);
});

/// Filters the Surah list dynamically based on user search input.
final filteredSurahListProvider = Provider<AsyncValue<List<Surah>>>((ref) {
  final listAsync = ref.watch(surahListProvider);
  final query = ref.watch(surahSearchQueryProvider);
  if (ref.watch(versePlaceProvider) != null) {
    return listAsync.whenData((_) => const []);
  }

  return listAsync.whenData((list) => searchSurahs(list, query));
});

/// A surah with its verses, see [QuranRepository.readSurah].
///
/// Kept while the app runs, but not the bundled copy, which stands in when
/// there is no internet: the next opening asks for the full one again.
final surahDetailProvider = StreamProvider.autoDispose.family<Surah, int>((
  ref,
  number,
) async* {
  final repo = ref.watch(quranRepositoryProvider);
  final kept = ref.keepAlive();
  var complete = false;
  try {
    await for (final surah in repo.readSurah(number)) {
      complete = !surah.bundled;
      yield surah;
    }
  } finally {
    if (!complete) kept.close();
  }
});

class QuranReaderPreferences {
  const QuranReaderPreferences({
    this.arabicFontSize = quranReaderDefaultArabicFontSize,
    this.showTransliteration = true,
    this.showTranslation = true,
    this.focusMode = false,
    this.goesOnWithNextSurah = false,
  });

  factory QuranReaderPreferences.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const QuranReaderPreferences();
    return QuranReaderPreferences(
      arabicFontSize: clampQuranArabicFontSize(
        (json['arabicFontSize'] as num?)?.toDouble() ??
            quranReaderDefaultArabicFontSize,
      ),
      showTransliteration: json['showTransliteration'] != false,
      showTranslation: json['showTranslation'] != false,
      focusMode: json['focusMode'] == true,
      goesOnWithNextSurah: json['goesOnWithNextSurah'] == true,
    );
  }

  final double arabicFontSize;
  final bool showTransliteration;
  final bool showTranslation;
  final bool focusMode;

  /// The recitation of a whole surah is followed by that of the next one.
  final bool goesOnWithNextSurah;

  QuranReaderPreferences copyWith({
    double? arabicFontSize,
    bool? showTransliteration,
    bool? showTranslation,
    bool? focusMode,
    bool? goesOnWithNextSurah,
  }) {
    return QuranReaderPreferences(
      arabicFontSize: arabicFontSize ?? this.arabicFontSize,
      showTransliteration: showTransliteration ?? this.showTransliteration,
      showTranslation: showTranslation ?? this.showTranslation,
      focusMode: focusMode ?? this.focusMode,
      goesOnWithNextSurah: goesOnWithNextSurah ?? this.goesOnWithNextSurah,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'arabicFontSize': arabicFontSize,
      'showTransliteration': showTransliteration,
      'showTranslation': showTranslation,
      'focusMode': focusMode,
      'goesOnWithNextSurah': goesOnWithNextSurah,
    };
  }
}

double clampQuranArabicFontSize(double value) {
  return value
      .clamp(quranReaderMinArabicFontSize, quranReaderMaxArabicFontSize)
      .toDouble();
}

class QuranReaderPreferencesNotifier
    extends StateNotifier<QuranReaderPreferences> {
  QuranReaderPreferencesNotifier() : super(_loadInitialState());

  static QuranReaderPreferences _loadInitialState() {
    try {
      final raw = HiveService.getSetting(_quranReaderPreferencesKey);
      if (raw is Map) return QuranReaderPreferences.fromJson(raw);
    } catch (_) {
      return const QuranReaderPreferences();
    }
    return const QuranReaderPreferences();
  }

  Future<void> updateArabicFontSize(double value) async {
    await _save(
      state.copyWith(arabicFontSize: clampQuranArabicFontSize(value)),
    );
  }

  Future<void> updateShowTransliteration(bool value) async {
    await _save(state.copyWith(showTransliteration: value));
  }

  Future<void> updateShowTranslation(bool value) async {
    await _save(state.copyWith(showTranslation: value));
  }

  Future<void> updateFocusMode(bool value) async {
    await _save(state.copyWith(focusMode: value));
  }

  Future<void> updateGoesOnWithNextSurah(bool value) async {
    await _save(state.copyWith(goesOnWithNextSurah: value));
  }

  Future<void> _save(QuranReaderPreferences next) async {
    state = next;
    await HiveService.saveSetting(_quranReaderPreferencesKey, next.toJson());
  }
}

final quranReaderPreferencesProvider =
    StateNotifierProvider<
      QuranReaderPreferencesNotifier,
      QuranReaderPreferences
    >((ref) {
      return QuranReaderPreferencesNotifier();
    });

// BOOKMARK STATES
class QuranBookmarksState {
  // Format: "surah:verse"

  QuranBookmarksState({
    this.lastReadSurah,
    this.lastReadVerse,
    this.lastReadSurahName,
    required this.bookmarkedKeys,
  });
  final int? lastReadSurah;
  final int? lastReadVerse;
  final String? lastReadSurahName;
  final Set<String> bookmarkedKeys;

  QuranBookmarksState copyWith({Set<String>? bookmarkedKeys}) {
    return QuranBookmarksState(
      lastReadSurah: lastReadSurah,
      lastReadVerse: lastReadVerse,
      lastReadSurahName: lastReadSurahName,
      bookmarkedKeys: bookmarkedKeys ?? this.bookmarkedKeys,
    );
  }
}

class QuranBookmarksNotifier extends StateNotifier<QuranBookmarksState> {
  QuranBookmarksNotifier() : super(_loadInitialState());

  static QuranBookmarksState _loadInitialState() {
    try {
      final box = HiveService.tryGetBox(HiveService.quranBookmarksBoxName);
      if (box == null) {
        return QuranBookmarksState(bookmarkedKeys: {});
      }

      // Load last read
      final lastReadMap = box.get('last_read');
      int? lastSurah;
      int? lastVerse;
      String? lastSurahName;
      if (lastReadMap != null && lastReadMap is Map) {
        lastSurah = lastReadMap['surah'] as int?;
        lastVerse = lastReadMap['verse'] as int?;
        lastSurahName = lastReadMap['surahName'] as String?;
      }

      // Load bookmarks
      final rawList = box.get('list', defaultValue: <dynamic>[]);
      final Set<String> bookmarkedKeys = {};
      if (rawList is List) {
        bookmarkedKeys.addAll(rawList.map((e) => e.toString()));
      } else if (rawList is Map) {
        bookmarkedKeys.addAll(rawList.keys.map((e) => e.toString()));
      }

      return QuranBookmarksState(
        lastReadSurah: lastSurah,
        lastReadVerse: lastVerse,
        lastReadSurahName: lastSurahName,
        bookmarkedKeys: bookmarkedKeys,
      );
    } catch (e) {
      // If Hive box is corrupted or not open, return empty state
      return QuranBookmarksState(bookmarkedKeys: {});
    }
  }

  Future<void> setLastRead(
    int surahNumber,
    int verseNumber,
    String surahName,
  ) => _saveLastRead((
    surah: surahNumber,
    verse: verseNumber,
    surahName: surahName,
  ));

  /// Takes the last change of the place back: it is the one of [before] again,
  /// or none.
  Future<void> restoreLastRead(QuranBookmarksState before) {
    final QuranBookmarksState(
      :lastReadSurah,
      :lastReadVerse,
      :lastReadSurahName,
    ) = before;
    return _saveLastRead(
      lastReadSurah == null
          ? null
          : (
              surah: lastReadSurah,
              verse: lastReadVerse,
              surahName: lastReadSurahName,
            ),
    );
  }

  Future<void> _saveLastRead(
    ({int surah, int? verse, String? surahName})? place,
  ) async {
    final box = HiveService.tryGetBox(HiveService.quranBookmarksBoxName);
    if (box == null) return;

    try {
      if (place == null) {
        await box.delete('last_read');
      } else {
        await box.put('last_read', {
          'surah': place.surah,
          'verse': place.verse,
          'surahName': place.surahName,
          'timestamp': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      debugPrint('Saving the last read verse failed: $e');
      HiveService.reportSaveFailure(e);
      return;
    }
    if (!mounted) return;
    state = QuranBookmarksState(
      lastReadSurah: place?.surah,
      lastReadVerse: place?.verse,
      lastReadSurahName: place?.surahName,
      bookmarkedKeys: state.bookmarkedKeys,
    );
  }

  Future<void> toggleBookmark(int surahNumber, int verseNumber) async {
    final box = HiveService.tryGetBox(HiveService.quranBookmarksBoxName);
    if (box == null) return;

    final key = '$surahNumber:$verseNumber';
    final updatedKeys = Set<String>.from(state.bookmarkedKeys);

    if (updatedKeys.contains(key)) {
      updatedKeys.remove(key);
    } else {
      updatedKeys.add(key);
    }

    // Update first: a second tap while the write is pending then works from
    // the new state instead of the old one (which left the star wrong).
    final previous = state;
    state = state.copyWith(bookmarkedKeys: updatedKeys);
    try {
      await box.put('list', updatedKeys.toList());
    } catch (e) {
      debugPrint('Saving bookmarks failed: $e');
      HiveService.reportSaveFailure(e);
      if (mounted) state = previous;
    }
  }

  bool isBookmarked(int surahNumber, int verseNumber) {
    return state.bookmarkedKeys.contains('$surahNumber:$verseNumber');
  }

  /// Parses raw "surah:verse" bookmark keys into sorted [surah, verse] pairs,
  /// safely skipping malformed/legacy keys (prevents crashes on int.parse).
  static List<List<int>> parseSortedBookmarkKeys(Iterable<String> keys) {
    final parsed = <List<int>>[];
    for (final key in keys) {
      final parts = key.split(':');
      if (parts.length != 2) continue;
      final s = int.tryParse(parts[0].trim());
      final v = int.tryParse(parts[1].trim());
      if (s == null || v == null) continue;
      parsed.add([s, v]);
    }
    parsed.sort(
      (a, b) => a[0] != b[0] ? a[0].compareTo(b[0]) : a[1].compareTo(b[1]),
    );
    return parsed;
  }
}

final quranBookmarksProvider =
    StateNotifierProvider<QuranBookmarksNotifier, QuranBookmarksState>((ref) {
      return QuranBookmarksNotifier();
    });

// AUDIO STATES
/// What somebody wants to hear of one surah.
typedef _Request = ({
  int surahNumber,
  String surahName,
  List<Verse> verses,
  bool repeat,
  bool isSurah,
});

/// One sound in the player. The basmalah has the number of its verse.
typedef _Part = ({_Request request, int verse});

/// Verses of one surah, both ends included.
typedef VerseRange = ({int first, int last});

class QuranAudioState {
  QuranAudioState({
    this.playingSurah,
    this.playingSurahName,
    this.playingVerse,
    this.isPlaying = false,
    this.isLoading = false,
    this.progress = Duration.zero,
    this.totalDuration = Duration.zero,
    this.failureCount = 0,
    this.repeating,
    this.stopsIn,
  });
  final int? playingSurah;

  /// Shown by the mini-player and on the lock screen.
  final String? playingSurahName;
  final int? playingVerse;
  final bool isPlaying;
  final bool isLoading;
  final Duration progress;
  final Duration totalDuration;

  /// Increments every time audio fails to load, so the UI can react to each
  /// failure (e.g. show a snackbar) even when two failures happen in a row.
  final int failureCount;

  /// The verses that are recited again and again until somebody stops them.
  /// Null while the recitation goes through once.
  final VerseRange? repeating;

  /// Minutes until the sleep timer ends the recitation, rounded up; 0 while
  /// the last verse is recited. Null without a timer.
  final int? stopsIn;

  /// True while something is loaded (playing or paused).
  bool get isActive => playingSurah != null;

  QuranAudioState copyWith({
    int? playingSurah,
    String? playingSurahName,
    int? playingVerse,
    bool? isPlaying,
    bool? isLoading,
    Duration? progress,
    Duration? totalDuration,
    int? failureCount,
    int? Function()? stopsIn,
  }) {
    // [repeating] belongs to the playback that was started with it.
    return QuranAudioState(
      playingSurah: playingSurah ?? this.playingSurah,
      playingSurahName: playingSurahName ?? this.playingSurahName,
      playingVerse: playingVerse ?? this.playingVerse,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      progress: progress ?? this.progress,
      totalDuration: totalDuration ?? this.totalDuration,
      failureCount: failureCount ?? this.failureCount,
      repeating: repeating,
      stopsIn: stopsIn == null ? this.stopsIn : stopsIn(),
    );
  }
}

/// Plays Quran recitation, also in the background.
///
/// A whole surah is handed to the native player as one playlist, so verses
/// keep advancing while the app is in the background and the lock-screen /
/// notification controls (via just_audio_background) can skip verses. Each
/// request gets a generation number so an "interrupted" error from a load
/// that was superseded (e.g. tapping another verse while one is loading) is
/// ignored instead of stopping the new request.
class QuranAudioNotifier extends StateNotifier<QuranAudioState> {
  QuranAudioNotifier(
    RecitationStore this._store,
    bool Function() this._goesOnWithNextSurah, {
    this.longestPause = const Duration(minutes: 10),
  }) : super(QuranAudioState()) {
    _listenToPlayer();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _watchPause());
  }

  /// For widget tests: holds [initial] without creating a platform player or
  /// listening to it.
  @visibleForTesting
  QuranAudioNotifier.withoutPlayer(super.initial)
    : _store = null,
      _goesOnWithNextSurah = null,
      longestPause = Duration.zero;

  final RecitationStore? _store;
  final bool Function()? _goesOnWithNextSurah;

  /// How long a recitation may stay paused behind other apps, see
  /// [BackgroundRecitation.staysWhilePaused].
  final Duration longestPause;
  AppLifecycleListener? _lifecycle;
  Timer? _pauseTimer;

  void _watchPause() {
    _pauseTimer?.cancel();
    if (!BackgroundRecitation.staysWhilePaused || !mounted) return;
    if (!state.isActive || state.isPlaying || state.isLoading) return;
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      return;
    }
    _pauseTimer = Timer(longestPause, stop);
  }

  void _listenToPlayer() {
    _playerStateSub = _audioPlayer.playerStateStream.listen((playerState) {
      if (!mounted || !state.isActive || _isFetching) return;
      final processingState = playerState.processingState;

      if (processingState == ProcessingState.completed) {
        // The whole playlist (or the single verse) has finished. Not the one
        // before, while the next is being loaded.
        if (_loadedGeneration == _generation) _goOnOrStop();
        return;
      }
      if (playerState.playing && !state.isPlaying) {
        _forgetPastSleepTime();
        unawaited(interruptions.onStarted());
      }
      state = state.copyWith(
        isPlaying: playerState.playing,
        isLoading:
            processingState == ProcessingState.loading ||
            processingState == ProcessingState.buffering,
      );
      _watchPause();
    });

    _indexSub = _audioPlayer.currentIndexStream.listen((index) {
      // Until the player has the new sounds, the index is that of the old ones.
      if (!mounted || !state.isActive || _loadedGeneration != _generation) {
        return;
      }
      if (index == null || index >= _parts.length) return;
      final (:request, :verse) = _parts[index];
      final isNextSurah =
          request.surahNumber > (_lastRequest?.surahNumber ?? 114);
      if (isNextSurah && !_wantsNextSurah) {
        // The switch was turned off a moment ago.
        stop();
        return;
      }
      _lastRequest = request;
      // The player also tells its index when something else has changed, such
      // as how much of the verse is loaded.
      final isNewSound = index != _heardIndex;
      _heardIndex = index;
      state = state.copyWith(
        playingSurah: request.surahNumber,
        playingSurahName: request.surahName,
        playingVerse: verse,
        progress: isNewSound ? Duration.zero : null,
      );
      _prepareNextSurah(index);
    });

    // Five times a second. The usual positionStream ticks 60 times a second in
    // a short verse, also while the phone is in a pocket.
    _positionSub = _audioPlayer.createPositionStream().listen((position) {
      if (!mounted || !state.isActive) return;
      state = state.copyWith(progress: position);
    });

    _durationSub = _audioPlayer.durationStream.listen((duration) {
      if (!mounted || duration == null) return;
      state = state.copyWith(totalDuration: duration);
    });

    // Errors while a later verse loads (e.g. the network drops mid-surah).
    // The player itself only goes idle, still "playing".
    _errorSub = _audioPlayer.errorStream.listen((error) {
      // [_play] hears by itself that a new recitation cannot be loaded. Until
      // then the error of the one before may come once more.
      if (!mounted || !state.isActive || _loadedGeneration != _generation) {
        return;
      }
      if (error.code != _aborted) _reportFailure(error);
    });
  }

  /// just_audio's code for loading that was ended on purpose.
  static const int _aborted = 10000000;

  AudioPlayer? _player;
  AudioPlayer get _audioPlayer =>
      _player ??= AudioPlayer(handleInterruptions: false);

  /// Pauses for the adhan or a call and goes on afterwards.
  @visibleForTesting
  late final interruptions = RecitationInterruptions(
    isPlaying: () => _player?.playing ?? false,
    pause: () => _player?.pause(),
    goOn: () {
      if (state.isActive) unawaited(resume());
    },
  );
  List<_Part> _parts = const [];
  int _generation = 0;

  /// The generation whose verses the player has.
  int _loadedGeneration = -1;

  /// The sound of [_parts] that the player was at last.
  int? _heardIndex;
  bool _sessionConfigured = false;
  int _failureCount = 0;

  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<int?>? _indexSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerException>? _errorSub;

  /// Without an explicit session, iOS uses a category that is muted by the
  /// ring/silent switch, so recitation plays with no sound on silenced
  /// iPhones. The music preset uses the playback category instead.
  Future<void> _ensureAudioSession() async {
    if (_sessionConfigured) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _sessionConfigured = true;
      interruptions.listenTo(session);
    } catch (error) {
      // Playback can still work with the default session; retry next time.
      debugPrint('Failed to configure Quran audio session: $error');
    }
  }

  /// The last playback request and where it failed, so [retryAfterFailure]
  /// can continue from the verse that could not be loaded.
  _Request? _lastRequest;
  int? _failedVerse;

  /// Whether [retryAfterFailure] has something to retry.
  bool get canRetry => _lastRequest != null && _failedVerse != null;

  /// Restarts the playback that last failed (e.g. after the connection
  /// dropped mid-surah) from the verse that failed to load.
  Future<void> retryAfterFailure() async {
    final request = _lastRequest;
    final failedVerse = _failedVerse;
    if (request == null || failedVerse == null) return;
    _failedVerse = null;
    await _play(request, startAtVerse: failedVerse);
  }

  void _reportFailure(Object error) {
    debugPrint('Quran audio failed to load: $error');
    _failedVerse = state.playingVerse;
    _failureCount++;
    _generation++;
    _parts = const [];
    _audioPlayer.stop().catchError((Object _) {});
    // The timer goes on for whoever tries again.
    state = QuranAudioState(failureCount: _failureCount, stopsIn: _takeTimer());
  }

  DateTime? _sleepAt;
  Timer? _sleepTimer;

  /// True while the last verse before the end of the sleep timer is recited.
  /// The player no longer has the verses after it.
  bool _isLastVerse = false;

  /// Ends the recitation after [time], when the verse of that moment is
  /// finished. Null takes the timer away.
  Future<void> setSleepTimer(Duration? time) async {
    if (!mounted) return;
    _sleepAt = time == null ? null : DateTime.now().add(time);
    final wasLastVerse = _isLastVerse;
    _isLastVerse = false;
    _countDown();
    if (wasLastVerse) await _goOnAfterThisVerse();
  }

  /// Keeps [QuranAudioState.stopsIn] right: wakes up once a minute.
  void _countDown() {
    _sleepTimer?.cancel();
    if (!mounted) return;
    final left = _sleepAt?.difference(DateTime.now());
    if (left != null && left <= Duration.zero) {
      unawaited(_stopAfterThisVerse());
      return;
    }
    final minutes = left == null
        ? null
        : (left.inMicroseconds / Duration.microsecondsPerMinute).ceil();
    state = state.copyWith(stopsIn: () => minutes);
    if (left == null || minutes == null) return;
    _sleepTimer = Timer(left - Duration(minutes: minutes - 1), _countDown);
  }

  Future<void> _stopAfterThisVerse() async {
    _sleepAt = null;
    if (state.isLoading) return stop();
    if (!state.isPlaying) {
      state = state.copyWith(stopsIn: () => null);
      return;
    }
    final generation = _generation;
    // The last one with this number: the basmalah is followed by its verse.
    final next =
        _parts.lastIndexWhere(
          (part) =>
              part.request.surahNumber == state.playingSurah &&
              part.verse == state.playingVerse,
        ) +
        1;
    _isLastVerse = true;
    state = state.copyWith(stopsIn: () => 0);
    try {
      await _audioPlayer.setLoopMode(LoopMode.off);
      if (!mounted || generation != _generation || !_isLastVerse) return;
      final sources = _audioPlayer.audioSources;
      if (next >= sources.length) return;
      _taken = sources.sublist(next);
      await _audioPlayer.removeAudioSourceRange(next, sources.length);
    } catch (error) {
      debugPrint('Ending the recitation after this verse failed: $error');
      if (mounted && generation == _generation) await stop();
    }
  }

  /// What [_stopAfterThisVerse] took from the player.
  List<AudioSource> _taken = const [];

  /// Gives the verses after this one back to the player. The verse itself is
  /// left alone: it goes on where it is, or stays paused.
  Future<void> _goOnAfterThisVerse() async {
    final generation = _generation;
    final taken = _taken;
    _taken = const [];
    try {
      if (taken.isNotEmpty) {
        await _audioPlayer.addAudioSources([
          for (final source in taken.cast<UriAudioSource>())
            AudioSource.uri(source.uri, tag: source.tag),
        ]);
      }
      if (!mounted || generation != _generation || _isLastVerse) return;
      if (state.repeating != null) await _audioPlayer.setLoopMode(LoopMode.all);
      final index = _audioPlayer.currentIndex;
      if (index != null && index < _parts.length) _prepareNextSurah(index);
    } catch (error) {
      debugPrint('Going on after this verse failed: $error');
      if (mounted && generation == _generation) await stop();
    }
  }

  /// While the recitation is paused the phone may sleep, and the timer with
  /// it. Whoever goes on after its time is awake.
  void _forgetPastSleepTime() {
    if (_sleepAt?.isBefore(DateTime.now()) ?? false) setSleepTimer(null);
  }

  /// The minutes left for the recitation that follows the present one.
  int? _takeTimer() {
    final stopsIn = _isLastVerse ? null : state.stopsIn;
    _isLastVerse = false;
    return stopsIn;
  }

  /// The verses that are kept on the phone; the others are streamed.
  Future<Uri? Function(int verse)> _filesOf(int surah) async {
    try {
      return await _store?.filesOf(surah) ?? (_) => null;
    } catch (error) {
      debugPrint('Looking for the kept recitation failed: $error');
      return (_) => null;
    }
  }

  /// Longer parts are streamed in every round: fetching them first would take
  /// too long.
  static const int _versesToFetch = 20;
  static const Duration _patience = Duration(seconds: 10);

  /// Completed to end the fetching of a part before it is there.
  Completer<void>? _fetching;

  /// While true, the player still holds what was played before.
  bool get _isFetching => _fetching != null;

  void _endFetching() {
    final fetching = _fetching;
    _fetching = null;
    if (fetching != null && !fetching.isCompleted) fetching.complete();
  }

  /// Brings a short part onto the phone before it is repeated, so the internet
  /// is needed for one round only. Verses that are not there in time are
  /// streamed.
  Future<void> _fetchForRepeating(int surah, List<Verse> verses) async {
    final store = _store;
    if (store == null || verses.length > _versesToFetch) return;
    final fetching = _fetching = Completer<void>();
    state = state.copyWith(isPlaying: false, isLoading: true);
    final timer = Timer(_patience, () {
      if (!fetching.isCompleted) fetching.complete();
    });
    try {
      await _audioPlayer.pause();
      await Future.any([
        store.fetchForRepeating(surah, {
          if (_startsWithBasmalah(surah, verses))
            RecitationStore.basmalah: Verse.recitationUrl(1),
          for (final verse in verses) verse.number: verse.audioUrl,
        }, stopped: fetching.future),
        fetching.future,
      ]);
    } catch (error) {
      debugPrint('Fetching the verses to repeat failed: $error');
    } finally {
      timer.cancel();
      if (identical(_fetching, fetching)) _fetching = null;
    }
  }

  /// The files of verse 1 do not contain the basmalah.
  static bool _startsWithBasmalah(int surah, List<Verse> verses) =>
      verses.first.number == 1 && opensWithBasmalah(surah);

  /// What the player gets: the verses of [request], with the basmalah before
  /// verse 1.
  List<(_Part, AudioSource)> _soundsOf(
    _Request request,
    Uri? Function(int verse) fileOf,
  ) {
    final (:surahNumber, :surahName, :verses, repeat: _, isSurah: _) = request;
    (_Part, AudioSource) sound(int number, int verse, Uri file) => (
      (request: request, verse: verse),
      AudioSource.uri(
        file,
        tag: MediaItem(
          id: '$surahNumber:$number',
          title: 'QS. $surahName · Ayat $verse',
          album: 'Murotal Al-Qur\'an',
          artist: 'Mishary Rashid Alafasy',
        ),
      ),
    );

    const basmalah = RecitationStore.basmalah;
    final kept = fileOf(basmalah);
    final needsBasmalah = _startsWithBasmalah(surahNumber, verses);
    // Kept by an older version, without the basmalah. It has to work without
    // internet.
    final lacksBasmalah = needsBasmalah && kept == null && fileOf(1) != null;
    if (lacksBasmalah) unawaited(_keepBasmalah());
    return [
      if (needsBasmalah && !lacksBasmalah)
        sound(basmalah, 1, kept ?? Uri.parse(Verse.recitationUrl(1))),
      for (final Verse(:number, :audioUrl) in verses)
        sound(number, number, fileOf(number) ?? Uri.parse(audioUrl)),
    ];
  }

  /// Gets the basmalah for the next time.
  Future<void> _keepBasmalah() async {
    try {
      await _store?.keepBasmalah(stopped: Completer<void>().future);
    } catch (error) {
      debugPrint('Fetching the basmalah failed: $error');
    }
  }

  /// [_Request.verses] are those that have a recitation.
  static _Request _requestFor(
    int surahNumber,
    String surahName,
    List<Verse> verses, {
    bool repeat = false,
    bool isSurah = false,
  }) => (
    surahNumber: surahNumber,
    surahName: surahName,
    verses: [
      for (final verse in verses)
        if (verse.audioUrl.isNotEmpty) verse,
    ],
    repeat: repeat,
    isSurah: isSurah,
  );

  Future<void> _play(_Request request, {int? startAtVerse}) async {
    final (:surahNumber, :surahName, :verses, :repeat, isSurah: _) = request;
    if (verses.isEmpty || !mounted) return;

    final generation = ++_generation;
    _endFetching();
    interruptions.forget();
    _lastRequest = request;
    _failedVerse = null;
    _taken = const [];
    _heardIndex = null;
    _parts = [
      for (final verse in verses) (request: request, verse: verse.number),
    ];
    final startVerse = verses.any((verse) => verse.number == startAtVerse)
        ? startAtVerse!
        : verses.first.number;
    state = QuranAudioState(
      playingSurah: surahNumber,
      playingSurahName: surahName,
      playingVerse: startVerse,
      isLoading: true,
      failureCount: _failureCount,
      repeating: repeat
          ? (first: verses.first.number, last: verses.last.number)
          : null,
      stopsIn: _takeTimer(),
    );

    try {
      await _ensureAudioSession();
      if (!mounted || generation != _generation) return;
      if (repeat) await _fetchForRepeating(surahNumber, verses);
      if (!mounted || generation != _generation) return;
      final fileOf = await _filesOf(surahNumber);
      if (!mounted || generation != _generation) return;
      final sounds = _soundsOf(request, fileOf);
      _parts = [for (final (part, _) in sounds) part];
      final start = _parts.indexWhere((part) => part.verse == startVerse);
      await _audioPlayer.setLoopMode(repeat ? LoopMode.all : LoopMode.off);
      if (!mounted || generation != _generation) return;
      await _audioPlayer.setAudioSources([
        for (final (_, source) in sounds) source,
      ], initialIndex: start);
      if (!mounted || generation != _generation) return;
      _loadedGeneration = generation;
      // play() completes only when playback pauses or stops, so it is not
      // awaited; its errors still surface through errorStream.
      unawaited(_audioPlayer.play().catchError((Object _) {}));
      _prepareNextSurah(start);
    } catch (error) {
      // A newer request superseded this one: its error is expected.
      if (!mounted || generation != _generation) return;
      _reportFailure(error);
    }
  }

  bool get _wantsNextSurah => _goesOnWithNextSurah?.call() ?? false;

  bool _goesOnAfter(_Request request) =>
      request.isSurah &&
      request.surahNumber < 114 &&
      !_isLastVerse &&
      _wantsNextSurah;

  /// So many sounds before the end the next surah is given to the player.
  static const int _soundsAhead = 3;

  /// The playback and the surah whose successor the player gets.
  (int, int)? _prepared;

  /// Puts the next surah behind this one in time, so that the player does not
  /// come to an end: in the background Android 12 and later would not let it go
  /// on after that.
  Future<void> _prepareNextSurah(int index) async {
    final last = _parts.last.request;
    if (index < _parts.length - _soundsAhead || !_goesOnAfter(last)) return;
    final generation = _generation;
    final preparing = (generation, last.surahNumber);
    if (_prepared == preparing) return;
    _prepared = preparing;
    try {
      final surah = await BundledQuran().surah(last.surahNumber + 1);
      final fileOf = await _filesOf(surah.number);
      if (!mounted || generation != _generation) return;
      if (!_goesOnAfter(last)) {
        _prepared = null;
        return;
      }
      final sounds = _soundsOf(
        _requestFor(surah.number, surah.name, surah.verses!, isSurah: true),
        fileOf,
      );
      _parts = [..._parts, for (final (part, _) in sounds) part];
      await _audioPlayer.addAudioSources([
        for (final (_, source) in sounds) source,
      ]);
    } catch (error) {
      // [_goOnOrStop] tries once more.
      debugPrint('Preparing the next surah failed: $error');
    }
  }

  Future<void> playVerse({
    required int surahNumber,
    required int verseNumber,
    required String audioUrl,
    String? surahName,
  }) async {
    await _play(
      _requestFor(surahNumber, surahName ?? 'Surah $surahNumber', [
        Verse(
          number: verseNumber,
          arabic: '',
          latin: '',
          translation: '',
          audioUrl: audioUrl,
        ),
      ]),
    );
  }

  /// Recites [surah] to its end, beginning with verse [from].
  Future<void> playSurahSequentially(Surah surah, {int from = 1}) => _play(
    _requestFor(
      surah.number,
      surah.name,
      surah.verses ?? const [],
      isSurah: true,
    ),
    startAtVerse: from,
  );

  /// The player came to the end. That is before the next surah when the switch
  /// was turned on during the last verse, or when it could not be prepared.
  Future<void> _goOnOrStop() async {
    final request = _lastRequest;
    if (request == null || !_goesOnAfter(request)) return stop();
    final generation = ++_generation;
    state = state.copyWith(isPlaying: false, isLoading: true);
    try {
      final next = await BundledQuran().surah(request.surahNumber + 1);
      if (!mounted || generation != _generation) return;
      await playSurahSequentially(next);
    } catch (error) {
      debugPrint('Going on with the next surah failed: $error');
      if (mounted && generation == _generation) await stop();
    }
  }

  /// Recites the verses of [range] in turn, and starts again after the last
  /// one until [stop].
  Future<void> repeatVerses(Surah surah, VerseRange range) => _play(
    _requestFor(surah.number, surah.name, [
      for (final verse in surah.verses ?? const <Verse>[])
        if (verse.number >= range.first && verse.number <= range.last) verse,
    ], repeat: true),
  );

  /// Jumps to [verseNumber] inside the surah playlist that is already
  /// loaded (e.g. from "Play all"), so playback continues with the following
  /// verses. Returns false when that surah's playlist is not loaded; callers
  /// then start a new playback.
  Future<bool> seekToVerse(int surahNumber, int verseNumber) async {
    if (!mounted || state.playingSurah != surahNumber) return false;
    if (_parts.length < 2 || _isLastVerse) return false;
    final index = _parts.indexWhere(
      (part) =>
          part.request.surahNumber == surahNumber && part.verse == verseNumber,
    );
    if (index < 0) return false;
    // The part is about to start.
    if (_isFetching) return true;
    try {
      await _audioPlayer.seek(Duration.zero, index: index);
      if (!_audioPlayer.playing) {
        await _ensureAudioSession();
        unawaited(_audioPlayer.play().catchError((Object _) {}));
      }
      return true;
    } catch (error) {
      debugPrint('Seeking to verse $verseNumber failed: $error');
      return false;
    }
  }

  Future<void> pause() async {
    if (!mounted) return;
    interruptions.forget();
    await _audioPlayer.pause();
  }

  Future<void> resume() async {
    if (!mounted || _isFetching) return;
    await _ensureAudioSession();
    unawaited(_audioPlayer.play().catchError((Object _) {}));
  }

  bool get hasNext => _player?.hasNext ?? false;
  bool get hasPrevious => _player?.hasPrevious ?? false;

  Future<void> stop() async {
    _generation++;
    _endFetching();
    interruptions.forget();
    _parts = const [];
    _sleepTimer?.cancel();
    _pauseTimer?.cancel();
    _sleepAt = null;
    _isLastVerse = false;
    if (mounted) state = QuranAudioState(failureCount: _failureCount);
    try {
      await _audioPlayer.stop();
    } catch (error) {
      debugPrint('Stopping Quran audio failed: $error');
    }
  }

  @override
  void dispose() {
    _endFetching();
    interruptions.dispose();
    _sleepTimer?.cancel();
    _pauseTimer?.cancel();
    _lifecycle?.dispose();
    _playerStateSub?.cancel();
    _indexSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _errorSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}

final recitationStoreProvider = Provider<RecitationStore>(
  (ref) => RecitationStore(),
);

final quranAudioProvider =
    StateNotifierProvider<QuranAudioNotifier, QuranAudioState>((ref) {
      return QuranAudioNotifier(
        ref.watch(recitationStoreProvider),
        () => ref.read(quranReaderPreferencesProvider).goesOnWithNextSurah,
      );
    });
