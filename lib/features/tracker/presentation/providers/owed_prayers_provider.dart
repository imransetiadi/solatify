import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/features/tracker/domain/entities/owed_prayers.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_write_failure_provider.dart';

class OwedPrayersNotifier extends StateNotifier<OwedPrayers> {
  OwedPrayersNotifier(super.initial, {void Function()? onWriteFailed})
    : _onWriteFailed = onWriteFailed;

  /// In the settings box, so it is part of the backup.
  static const storageKey = 'owed_prayers';

  final void Function()? _onWriteFailed;

  OwedPrayers get current => state;

  Future<void> set(OwedPrayers owed) async {
    final previous = state;
    state = owed;
    try {
      final box = await Hive.openBox<dynamic>(HiveConstants.settingsBox);
      await box.put(storageKey, owed.toJson());
    } catch (e) {
      debugPrint('Saving the owed prayers failed: $e');
      if (!mounted) return;
      state = previous;
      _onWriteFailed?.call();
    }
  }
}

final owedPrayersProvider =
    StateNotifierProvider<OwedPrayersNotifier, OwedPrayers>((ref) {
      final box = Hive.isBoxOpen(HiveConstants.settingsBox)
          ? Hive.box<dynamic>(HiveConstants.settingsBox)
          : null;
      return OwedPrayersNotifier(
        OwedPrayers.fromJson(box?.get(OwedPrayersNotifier.storageKey)),
        onWriteFailed: () =>
            ref.read(trackerWriteFailureProvider.notifier).state++,
      );
    });
