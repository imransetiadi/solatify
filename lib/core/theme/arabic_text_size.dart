import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';

const double arabicTextMinSize = 24;
const double arabicTextMaxSize = 40;
const double arabicTextDefaultSize = 24;

/// Size of the Arabic in duas, dhikr, the prayer guide and the names of
/// Allah. The Qur'an reader has a size of its own.
class ArabicTextSizeNotifier extends StateNotifier<double> {
  ArabicTextSizeNotifier() : super(_stored());

  /// In the settings box, so it is part of the backup.
  static const storageKey = 'arabic_text_size';

  static double _stored() {
    final raw = HiveService.getSetting(storageKey);
    return _clamp(raw is num ? raw.toDouble() : arabicTextDefaultSize);
  }

  static double _clamp(double size) => size.isFinite
      ? size.clamp(arabicTextMinSize, arabicTextMaxSize)
      : arabicTextDefaultSize;

  Future<void> set(double size) async {
    state = _clamp(size);
    try {
      await HiveService.saveSetting(storageKey, state);
    } catch (e) {
      debugPrint('Saving the Arabic text size failed: $e');
    }
  }
}

final arabicTextSizeProvider =
    StateNotifierProvider<ArabicTextSizeNotifier, double>(
      (ref) => ArabicTextSizeNotifier(),
    );
