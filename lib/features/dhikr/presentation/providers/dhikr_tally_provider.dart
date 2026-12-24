import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';

/// The free counter: any dhikr, kept until the user starts again from zero.
@immutable
class DhikrTally {
  const DhikrTally({this.count = 0, this.goal = 33});

  /// A saved tally, or a new one when nothing readable is there.
  factory DhikrTally.fromStored(Object? stored) {
    if (stored is! Map) return const DhikrTally();
    int? read(String key) => switch (stored[key]) {
      final int value when value >= 0 => value,
      _ => null,
    };
    return DhikrTally(
      count: read('count') ?? 0,
      goal: read('goal') ?? const DhikrTally().goal,
    );
  }

  static const commonGoals = [33, 99, 100];
  static const maxGoal = 9999;

  final int count;

  /// 0 for no goal.
  final int goal;

  bool get goalReached => goal > 0 && count >= goal;

  /// The count stands on the goal, or on a multiple of it: counting goes on
  /// after the goal, and people who count in rounds feel each of them.
  bool get roundCompleted => goal > 0 && count > 0 && count % goal == 0;

  double get progress => goal == 0 ? 0 : (count / goal).clamp(0, 1).toDouble();

  Map<String, int> toStored() => {'count': count, 'goal': goal};

  DhikrTally copyWith({int? count, int? goal}) =>
      DhikrTally(count: count ?? this.count, goal: goal ?? this.goal);
}

class DhikrTallyNotifier extends StateNotifier<DhikrTally> {
  DhikrTallyNotifier()
    : super(DhikrTally.fromStored(HiveService.getSetting(storageKey)));

  @visibleForTesting
  static const storageKey = 'dhikr_tally';

  void add() => _change(state.copyWith(count: state.count + 1));

  void takeBack() {
    if (state.count > 0) _change(state.copyWith(count: state.count - 1));
  }

  void setCount(int count) => _change(state.copyWith(count: count));

  void setGoal(int goal) => _change(state.copyWith(goal: goal));

  void _change(DhikrTally next) {
    state = next;
    _save(next);
  }

  Future<void> _save(DhikrTally tally) async {
    try {
      await HiveService.tryGetBox(
        HiveService.settingsBoxName,
      )?.put(storageKey, tally.toStored());
    } catch (e) {
      debugPrint('Saving the dhikr tally failed: $e');
      reportCountNotSaved(e);
    }
  }
}

final dhikrTallyProvider =
    StateNotifierProvider<DhikrTallyNotifier, DhikrTally>(
      (ref) => DhikrTallyNotifier(),
    );

bool _isCountFailureTold = false;

/// Counting goes on when the counts cannot be saved. So the user is told once,
/// not again at every tap.
void reportCountNotSaved(Object error) {
  if (_isCountFailureTold) return;
  _isCountFailureTold = true;
  HiveService.reportSaveFailure(error);
}
