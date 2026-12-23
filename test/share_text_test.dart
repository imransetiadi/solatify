import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/share_text_button.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/islamic_content/presentation/providers/islamic_content_search_provider.dart';
import 'package:solatify/features/islamic_content/presentation/widgets/content_detail_sheet.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

const _shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> shared;
  late List<String> copied;
  late bool hasShareSheet;

  setUp(() {
    shared = [];
    copied = [];
    hasShareSheet = true;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_shareChannel, (call) async {
      if (!hasShareSheet) throw PlatformException(code: 'none');
      shared.add((call.arguments as Map)['text'] as String);
      return 'dev.fluttercommunity.plus/share/unavailable';
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(_shareChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
  });

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    String language = 'id',
    double width = 390,
    double textScale = 1,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('a verse', () {
    // As it comes from the internet: the source of its translation is unknown.
    final online = Surah(
      number: 112,
      name: 'Al-Ikhlas',
      translation: 'Ikhlas',
      translationEn: 'Sincerity',
      numberOfVerses: 1,
      revelation: 'Makkiyyah',
      verses: [
        Verse(
          number: 1,
          arabic: 'قُلْ هُوَ اللَّهُ أَحَدٌ',
          latin: 'Qul huwal laahu ahad',
          translation: 'Katakanlah',
          translationEn: 'Say',
          audioUrl: '',
        ),
      ],
    );

    Future<void> open(
      WidgetTester tester,
      Surah surah, {
      String language = 'id',
      QuranReaderPreferences preferences = const QuranReaderPreferences(),
      double width = 390,
      double textScale = 1,
    }) => pump(
      tester,
      SurahDetailScreen(surahId: surah.number),
      language: language,
      width: width,
      textScale: textScale,
      overrides: [
        surahDetailProvider.overrideWith((ref, number) => Stream.value(surah)),
        quranReaderPreferencesProvider.overrideWith(
          (ref) => _Preferences(preferences),
        ),
      ],
    );

    testWidgets('is shared the way it is shown, with its place', (
      tester,
    ) async {
      await open(tester, online);
      await tester.tap(find.byTooltip('Bagikan ayat'));
      await tester.pumpAndSettle();
      expect(shared, [
        'قُلْ هُوَ اللَّهُ أَحَدٌ\n\n'
            'Qul huwal laahu ahad\n\n'
            'Katakanlah\n\n'
            'QS. Al-Ikhlas: 1',
      ]);
      expect(copied, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('leaves out what the reader has hidden', (tester) async {
      await open(
        tester,
        online,
        language: 'en',
        preferences: const QuranReaderPreferences(showTransliteration: false),
      );
      await tester.tap(find.byTooltip('Share verse'));
      await tester.pumpAndSettle();
      expect(shared, [
        'قُلْ هُوَ اللَّهُ أَحَدٌ\n\nSay\n\nQur\'an, Al-Ikhlas: 1',
      ]);
    });

    testWidgets('names Tanzil and the Ministry when it is their text', (
      tester,
    ) async {
      final surah = await tester.runAsync(() => BundledQuran().surah(112));
      await open(tester, surah!);
      await tester.tap(find.byTooltip('Bagikan ayat').first);
      await tester.pumpAndSettle();
      final text = shared.single;
      expect(text, endsWith('QS. Al-Ikhlas: 1\n${BundledQuran.attributionId}'));
      expect(text, isNot(contains('بِسْمِ')), reason: 'not part of verse 1');
    });

    testWidgets('has room for the button on a small phone', (tester) async {
      await open(tester, online, width: 320, textScale: 1.6);
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(find.widgetWithIcon(IconButton, Icons.adaptive.share))
            .shortestSide,
        greaterThanOrEqualTo(48),
      );
    });
  });

  testWidgets('a dua is shared with its title and source', (tester) async {
    await pump(tester, const DuasScreen());
    await tester.enterText(find.byType(TextField), 'Doa Sebelum Tidur');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(GlassContainer, 'Doa Sebelum Tidur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bagikan'));
    await tester.pumpAndSettle();
    final paragraphs = shared.single.split('\n\n');
    expect(paragraphs, hasLength(5));
    expect(paragraphs.first, 'Doa Sebelum Tidur');
    expect(paragraphs.last, startsWith('Sumber: '));
  });

  testWidgets('without a share sheet the text is copied, and it says so', (
    tester,
  ) async {
    hasShareSheet = false;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final items = (await tester.runAsync(
      () => container.read(islamicContentSearchIndexProvider.future),
    ))!;
    final step = items.firstWhere((item) => item.meaning.isNotEmpty);
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showContentDetailSheet(context, item: step, onOpenList: () {}),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bagikan'));
    await tester.pumpAndSettle();
    final text = copied.single;
    expect(text, startsWith(step.title));
    // What to do comes before what to recite, as in the sheet.
    expect(
      text.indexOf(step.subtitle.split(' • ').first),
      lessThan(text.indexOf(step.arabicText)),
    );
    expect(find.byTooltip('Teks disalin'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  test('paragraphs without text leave no gap', () {
    expect(ShareTextButton.join(['a ', '', '  ', 'b']), 'a\n\nb');
  });
}

class _Preferences extends QuranReaderPreferencesNotifier {
  _Preferences(QuranReaderPreferences preferences) {
    state = preferences;
  }
}
