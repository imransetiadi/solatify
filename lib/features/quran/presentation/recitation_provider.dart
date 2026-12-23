import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';

enum RecitationStatus {
  /// Waits for another surah to be ready.
  waiting,
  downloading,

  /// Some verses are there; it can go on.
  stopped,
  kept,
}

class SurahRecitation {
  const SurahRecitation({
    required this.status,
    this.verses = 0,
    this.bytes = 0,
  });

  final RecitationStatus status;

  /// How many verses are on the phone.
  final int verses;

  /// The space they take, unknown (0) during a download.
  final int bytes;

  bool get isRunning =>
      status == RecitationStatus.waiting ||
      status == RecitationStatus.downloading;
}

enum RecitationFailure { connection, space }

class RecitationsState {
  const RecitationsState({
    this.bySurah = const {},
    this.failure,
    this.failureCount = 0,
  });

  /// By surah number; surahs that are not there at all have no entry.
  final Map<int, SurahRecitation> bySurah;

  /// What went wrong last; [failureCount] goes up every time.
  final RecitationFailure? failure;
  final int failureCount;

  int get bytes =>
      bySurah.values.fold(0, (sum, recitation) => sum + recitation.bytes);
}

class _Wanted {
  _Wanted(this.surah, {required this.firstAyah});

  final Surah surah;
  final int firstAyah;
  final Completer<void> stopped = Completer();

  /// Starts again without the user's doing, so a failure is not told again.
  bool isAgain = false;
}

/// Keeps recitations on the phone, one surah after the other.
class RecitationsNotifier extends StateNotifier<RecitationsState>
    with WidgetsBindingObserver {
  RecitationsNotifier(this._store) : super(const RecitationsState()) {
    WidgetsBinding.instance.addObserver(this);
    unawaited(_readFiles());
  }

  final RecitationStore _store;
  final Queue<_Wanted> _queue = Queue();
  _Wanted? _current;

  /// Broken off by the connection, which Android takes from an app in the
  /// background. They go on when the app is back on the screen.
  final List<_Wanted> _brokenOff = [];

  Future<void> _readFiles() async {
    try {
      final files = await _store.all();
      if (!mounted) return;
      state = RecitationsState(
        bySurah: {
          for (final MapEntry(key: surah, value: kept) in files.entries)
            // None: broken off before the first verse was there.
            if (kept.verses > 0) surah: _onPhone(kept),
          // What was asked for in the meantime.
          ...state.bySurah,
        },
        failure: state.failure,
        failureCount: state.failureCount,
      );
    } catch (e) {
      debugPrint('Reading the kept recitations failed: $e');
    }
  }

  static SurahRecitation _onPhone(KeptFiles kept) => SurahRecitation(
    status: kept.isComplete ? RecitationStatus.kept : RecitationStatus.stopped,
    verses: kept.verses,
    bytes: kept.bytes,
  );

  /// Downloads the recitation of [surah], or the rest of it. [surahs] is the
  /// whole list, for the place of its verses in the Qur'an.
  void keep(Surah surah, List<Surah> surahs) {
    final now = state.bySurah[surah.number];
    if (now != null && (now.isRunning || now.status == RecitationStatus.kept)) {
      return;
    }
    var firstAyah = 1;
    for (final before in surahs) {
      if (before.number < surah.number) firstAyah += before.numberOfVerses;
    }
    _brokenOff.removeWhere((wanted) => wanted.surah.number == surah.number);
    _add(_Wanted(surah, firstAyah: firstAyah));
  }

  void _add(_Wanted wanted) {
    _queue.add(wanted);
    _show(
      wanted.surah.number,
      SurahRecitation(
        status: RecitationStatus.waiting,
        verses: state.bySurah[wanted.surah.number]?.verses ?? 0,
      ),
    );
    if (_current == null) unawaited(_work());
  }

  /// Stops the download; the verses that are there stay for later.
  Future<void> stop(int surah) async {
    bool isIt(_Wanted wanted) => wanted.surah.number == surah;
    _queue.removeWhere(isIt);
    _brokenOff.removeWhere(isIt);
    final current = _current;
    if (current != null && isIt(current) && !current.stopped.isCompleted) {
      current.stopped.complete();
    }
    await _showFilesOf(surah);
  }

  Future<void> delete(int surah) async {
    await stop(surah);
    try {
      await _store.delete(surah);
    } catch (e) {
      debugPrint('Deleting the recitation of $surah failed: $e');
    }
    await _showFilesOf(surah);
  }

  Future<void> _work() async {
    while (mounted && _queue.isNotEmpty) {
      final wanted = _current = _queue.removeFirst();
      final surah = wanted.surah.number;
      RecitationFailure? failure;
      try {
        await _store.download(
          surah,
          firstAyah: wanted.firstAyah,
          verses: wanted.surah.numberOfVerses,
          onProgress: (verses) {
            if (wanted.stopped.isCompleted) return;
            _show(
              surah,
              SurahRecitation(
                status: RecitationStatus.downloading,
                verses: verses,
              ),
            );
          },
          stopped: wanted.stopped.future,
        );
      } on FileSystemException catch (e) {
        debugPrint('Storing the recitation of $surah failed: $e');
        failure = RecitationFailure.space;
      } catch (e) {
        debugPrint('Downloading the recitation of $surah failed: $e');
        failure = RecitationFailure.connection;
      }
      if (!mounted) return;
      if (!wanted.stopped.isCompleted) {
        await _showFilesOf(surah);
        if (failure != null) await _breakOff(wanted, failure);
      }
      _current = null;
    }
  }

  /// The surahs that wait would fail as well.
  Future<void> _breakOff(_Wanted wanted, RecitationFailure failure) async {
    final all = [wanted, ..._queue];
    _queue.clear();
    if (failure == RecitationFailure.connection) _brokenOff.addAll(all);
    for (final other in all.skip(1)) {
      await _showFilesOf(other.surah.number);
    }
    if (!mounted || wanted.isAgain) return;
    state = RecitationsState(
      bySurah: state.bySurah,
      failure: failure,
      failureCount: state.failureCount + 1,
    );
  }

  /// Goes on with what the connection broke off.
  void goOn({bool isAgain = false}) {
    final all = [..._brokenOff];
    _brokenOff.clear();
    for (final wanted in all) {
      _add(wanted..isAgain = isAgain);
    }
  }

  Future<void> _showFilesOf(int surah) async {
    try {
      final kept = (await _store.all())[surah];
      _show(surah, kept == null || kept.verses == 0 ? null : _onPhone(kept));
    } catch (e) {
      debugPrint('Reading the recitation of $surah failed: $e');
      _show(surah, null);
    }
  }

  void _show(int surah, SurahRecitation? recitation) {
    if (!mounted) return;
    state = RecitationsState(
      bySurah: {
        for (final entry in state.bySurah.entries)
          if (entry.key != surah) entry.key: entry.value,
        surah: ?recitation,
      },
      failure: state.failure,
      failureCount: state.failureCount,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) goOn(isAgain: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final current = _current;
    if (current != null && !current.stopped.isCompleted) {
      current.stopped.complete();
    }
    super.dispose();
  }
}

final recitationsProvider =
    StateNotifierProvider<RecitationsNotifier, RecitationsState>(
      (ref) => RecitationsNotifier(ref.watch(recitationStoreProvider)),
    );
