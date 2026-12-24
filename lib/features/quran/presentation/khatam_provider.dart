import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';

/// The target to finish the Qur'an, or null when there is none. Kept with
/// the bookmarks, so it is part of the backup file.
final khatamPlanProvider =
    StateNotifierProvider<KhatamPlanNotifier, KhatamPlan?>(
      (ref) => KhatamPlanNotifier(),
    );

class KhatamPlanNotifier extends StateNotifier<KhatamPlan?> {
  KhatamPlanNotifier()
    : super(
        KhatamPlan.fromMap(
          HiveService.tryGetBox(HiveService.quranBookmarksBoxName)?.get(_key),
        ),
      );

  static const _key = 'khatam';

  /// Saves [plan]; null removes the target.
  Future<void> set(KhatamPlan? plan) async {
    final box = HiveService.tryGetBox(HiveService.quranBookmarksBoxName);
    if (box == null) return;
    // Shown first: a second tap while the write is pending then works from
    // the new state.
    final previous = state;
    state = plan;
    try {
      await (plan == null ? box.delete(_key) : box.put(_key, plan.toMap()));
    } catch (error) {
      debugPrint('Saving the khatam target failed: $error');
      HiveService.reportSaveFailure(error);
      if (mounted) state = previous;
    }
  }
}

/// The last day of a Ramadan that ends in one week to three months from
/// [today], or null.
DateTime? endOfRamadanNear(
  DateTime today, {
  HijriCorrection hijri = const HijriCorrection(),
}) {
  DateTime? last;
  for (var days = 0; days <= 90; days++) {
    final day = addCalendarDays(today, days);
    if (ramadanDay(day, hijri: hijri) != null) {
      last = day;
    } else if (last != null) {
      return calendarDaysBetween(today, last) >= 6 ? last : null;
    }
  }
  return null;
}
