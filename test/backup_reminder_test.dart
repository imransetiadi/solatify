import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/settings/presentation/providers/backup_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_reminder_card.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

import 'support/contrast.dart';
import 'support/spoken.dart';

/// The card at the end of the tracker that asks for a backup.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const service = BackupService();
  late Directory folder;
  late bool isKept;
  late List<String> shared;

  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('backup_reminder');
    Hive.init(folder.path);
    await Hive.openBox<dynamic>('settings');
    isKept = true;
    shared = [];
  });
  tearDown(() async {
    await Hive.close();
    await folder.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pump(
    WidgetTester tester, {
    String language = 'id',
    double textScale = 1,
    ThemeData? theme,
    Size size = const Size(320, 640),
    Widget page = const Scaffold(
      body: SingleChildScrollView(child: BackupReminderCard()),
    ),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          backupSaverProvider.overrideWithValue(({
            required name,
            required contents,
            required title,
            origin,
          }) async {
            expect(name, matches(r'^solatify-backup-\d{4}-\d\d-\d\d\.json$'));
            expect(origin, isNotNull);
            shared.add(contents);
            return isKept;
          }),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(text));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await settle(tester);
  }

  final title = find.text('Simpan salinan catatan ibadahmu');
  Future<void> noted(WidgetTester tester, Future<void> Function() note) =>
      tester.runAsync(note);
  DateTime daysAgo(int days) => DateTime.now().subtract(Duration(days: days));

  testWidgets('a backup from the card ends the reminder', (tester) async {
    await pump(tester);
    expect(title, findsOneWidget);
    expect(find.textContaining('Terakhir'), findsNothing);

    // The user went back: nothing was saved.
    isKept = false;
    await tap(tester, 'Cadangkan ke file');
    expect(shared, hasLength(1));
    expect(title, findsOneWidget);
    expect(find.text('Cadangan sudah tersimpan.'), findsNothing);

    isKept = true;
    await tap(tester, 'Cadangkan ke file');
    expect((jsonDecode(shared.last) as Map)['app'], 'solatify');
    expect(title, findsNothing);
    expect(find.text('Cadangan sudah tersimpan.'), findsOneWidget);
    await pump(tester);
    expect(title, findsNothing);
  });

  testWidgets('it comes back when the backup is old', (tester) async {
    await noted(tester, () => service.recordBackup(now: daysAgo(29)));
    await pump(tester);
    expect(title, findsNothing);
    await noted(tester, () => service.recordBackup(now: daysAgo(31)));
    await pump(tester);
    expect(title, findsOneWidget);
    expect(find.textContaining('Terakhir dicadangkan: '), findsOneWidget);
  });

  testWidgets('"Later" hides it for a month', (tester) async {
    await pump(tester);
    await tap(tester, 'Nanti saja');
    expect(title, findsNothing);
    await pump(tester);
    expect(title, findsNothing);
    await noted(tester, () => service.putReminderOff(now: daysAgo(31)));
    await pump(tester);
    expect(title, findsOneWidget);
  });

  testWidgets('it stands at the end of the tracker once that is used', (
    tester,
  ) async {
    Future<void> pumpTracker() =>
        pump(tester, page: const TrackerScreen(), size: const Size(390, 3600));
    await tester.runAsync(() => Hive.openBox<dynamic>('prayer_tracker'));
    await pumpTracker();
    expect(find.text('Insight 7 Hari'), findsOneWidget);
    expect(title, findsNothing);

    await tester.runAsync(
      () => Hive.box<dynamic>('prayer_tracker').put('2026-12-01', {
        'date': '2026-12-01T00:00:00.000',
        'prayers': {'subuh': true},
        'habits': <String, bool>{},
      }),
    );
    await pumpTracker();
    expect(title, findsOneWidget);
    expect(
      tester.getTopLeft(title).dy,
      greaterThan(tester.getBottomLeft(find.text('Insight 7 Hari')).dy),
    );
  });

  group('on Android', () {
    late List<MethodCall> calls;
    late Future<Object?> Function() chosen;
    setUp(() {
      calls = [];
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(filesChannel, (call) {
            calls.add(call);
            return chosen();
          });
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(filesChannel, null);
    });
    Future<bool> save() =>
        saveBackupFile(name: 'a.json', contents: '{}', title: 'Cadangkan');

    test('the user chooses a place with the "save as" screen', () async {
      chosen = () async => true;
      expect(await save(), isTrue);
      expect(calls.single.method, 'save');
      expect(calls.single.arguments, {
        'name': 'a.json',
        'type': 'application/json',
        'contents': '{}',
      });
      chosen = () async => false;
      expect(await save(), isFalse);
    });

    test('the chosen file is read as it is, whatever its size', () async {
      const text = '{"tracker_custom_habits": ["Şükür", "ذِكْر"]}';
      chosen = () async => utf8.encode(text);
      expect(await openBackupFile(), text);
      expect(calls.single.method, 'open');
      expect(calls.single.arguments, {
        'types': ['application/json', 'application/octet-stream'],
      });

      chosen = () async => null;
      expect(await openBackupFile(), isNull);
      chosen = () async => Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]);
      await expectLater(openBackupFile(), throwsFormatException);
      chosen = () async => throw PlatformException(code: 'not_read');
      await expectLater(openBackupFile(), throwsA(isA<PlatformException>()));
    });

    test('a file that was not written is not a backup', () async {
      chosen = () async => throw PlatformException(code: 'not_written');
      await expectLater(save(), throwsA(isA<PlatformException>()));
    });
  });

  for (final (name, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    testWidgets('large text fits and can be read, $name', (tester) async {
      final handle = tester.ensureSemantics();
      for (final language in ['id', 'en']) {
        await pump(tester, language: language, textScale: 1.5, theme: theme);
        expect(find.byType(FilledButton), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(await faintTexts(tester), isEmpty);
        expect(spokenFaults(tester), isEmpty);
      }
      handle.dispose();
    });
  }
}
