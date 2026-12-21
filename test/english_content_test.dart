import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/features/dhikr/presentation/providers/dhikr_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/prayer_guide/data/datasources/prayer_guide_local_data_source.dart';
import 'package:solatify/features/prayer_guide/presentation/prayer_guide_english.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/duas/data/datasources/dua_local_data_source.dart';
import 'package:solatify/features/islamic_tips/data/datasources/islamic_tip_local_data_source.dart';

/// Every piece of content shown in English mode must have an English text;
/// a missing entry silently falls back to Indonesian.
void main() {
  const en = AppLocalizations(Locale('en'));

  List<String> untranslated(Iterable<String> texts) => [
    for (final t in texts.toSet())
      if (en.tr(t) == t) t,
  ];

  test('every dua has an English title and meaning', () async {
    final duas = await const DuaLocalDataSourceImpl().getDuas();
    final missing = untranslated([
      for (final d in duas) ...[d.title, d.meaning, d.category],
    ]);
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('every Islamic tip has an English title, text and category', () async {
    final tips = await const IslamicTipLocalDataSourceImpl().getIslamicTips();
    final missing = untranslated([
      for (final t in tips) ...[t.title, t.content, t.category],
    ]);
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('every morning and evening dhikr has English text', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final all = [
      ...container.read(morningDhikrProvider),
      ...container.read(eveningDhikrProvider),
    ];
    for (final d in all) {
      expect(d.titleEn, isNotEmpty, reason: d.title);
      expect(d.meaningEn, isNotEmpty, reason: d.title);
      if (d.note.isNotEmpty) expect(d.noteEn, isNotEmpty, reason: d.note);
      expect(d.titleFor(english: false), d.title);
      expect(d.meaningFor(english: true), d.meaningEn);
    }
  });

  test('every prayer guide text has English', () {
    const source = PrayerGuideLocalDataSource();
    final texts = <String>[
      for (final s in source.getSummaries()) ...[s.title, ...s.items],
      for (final s in source.getPrayerSteps()) ...[
        s.title,
        s.description,
        s.meaning,
        if (s.note.isNotEmpty) s.note,
      ],
      for (final d in source.getPostPrayerDhikr()) ...[d.title, d.meaning],
    ];
    final missing = [
      for (final t in texts.toSet())
        if (!prayerGuideEnglish.containsKey(t)) t,
    ];
    expect(missing, isEmpty, reason: missing.join('\n'));
    expect(en.guide('Ruku'), 'Bowing (Ruku’)');
    expect(const AppLocalizations(Locale('id')).guide('Ruku'), 'Ruku');
  });

  test(
    'every Hijri event has English, and no fixed date for Laylat al-Qadr',
    () {
      final events = buildHijriEvents(DateTime(2027, 1, 1));
      final missing = untranslated([
        for (final e in events) ...[e.nameId, e.description],
      ]);
      expect(missing, isEmpty, reason: missing.join('\n'));

      final lastTen = events.firstWhere(
        (e) => e.hijriMonth == 9 && e.hijriDay == 20,
      );
      expect(lastTen.description, contains('malam-malam ganjil'));
      expect(events.any((e) => e.nameId.contains('27 Ramadhan')), isFalse);
    },
  );
}
