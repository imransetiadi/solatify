import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';

/// Tens of thousands of towns, in memory only while one is being chosen.
final townSearchProvider = FutureProvider.autoDispose<TownSearch>((ref) async {
  try {
    return await BundledTowns().load();
  } catch (e) {
    debugPrint('Towns unavailable: $e');
    return BundledTowns.fallback;
  }
});
