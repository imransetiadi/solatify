import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/islamic_tips/domain/entities/islamic_tip.dart';
import 'package:solatify/features/islamic_tips/presentation/providers/tips_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The tip of the day was the fast of Arafah in the month of Rajab.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    for (final name in [HiveConstants.settingsBox, HiveConstants.trackerBox]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
  });

  tearDown(Hive.close);

  Future<IslamicTip> tipOn(DateTime day) async {
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => day)],
    );
    addTearDown(container.dispose);
    container.listen(randomTipProvider, (_, _) {});
    return container.read(randomTipProvider.future);
  }

  test('a tip for certain days is the tip of the day only on those', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final hijri = container.read(settingsProvider).hijri;
    final shown = <String>{};
    for (var i = 0; i < 1200; i++) {
      final day = DateTime(2026, 12, 28 + i, 9);
      final tip = await tipOn(day);
      shown.add(tip.title);
      if (tip.title == 'Puasa Arafah') {
        final date = hijri.dateOf(day);
        expect(date.hMonth, 12, reason: '$day');
        expect(date.hDay, lessThanOrEqualTo(9), reason: '$day');
      }
      if (tip.title == 'Membaca Surah Al-Kahf') {
        expect(day.weekday, anyOf(DateTime.thursday, DateTime.friday));
      }
    }
    // Nothing that suits every day is lost.
    expect(shown.length, greaterThanOrEqualTo(29));
    expect(shown, contains('Membaca Surah Al-Kahf'));
  });

  test('all tips stay in the list at any time', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final tips = await container.read(tipsProvider.future);
    expect(tips, hasLength(30));
    expect(
      {
        for (final tip in tips)
          if (tip.season != TipSeason.always) tip.title: tip.season,
      },
      {
        'Membaca Surah Al-Kahf': TipSeason.friday,
        'Puasa Arafah': TipSeason.arafah,
      },
    );
  });
}
