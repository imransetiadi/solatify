import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/time_to_act.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/action_message.dart';

import 'support/contrast.dart';
import 'support/cut_texts.dart';
import 'support/spoken.dart';

/// A message with a button is there long enough to use the button, also for
/// who first has to hear it, or needs longer to reach it.
void main() {
  const device = MethodChannel('solatify/android_device');
  late int undone;

  setUpAll(loadPhoneFonts);
  setUp(() => undone = 0);

  /// What Android answers for its setting "Time to take action".
  Future<void> askPhone(WidgetTester tester, Object? Function() answer) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      device,
      (call) async => call.method == 'timeToAct' ? answer() : null,
    );
    addTearDown(() async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        device,
        (_) async => 0,
      );
      await TimeToAct.read();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        device,
        null,
      );
    });
    await TimeToAct.read();
  }

  void useScreenReader(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Future<void> show(
    WidgetTester tester, {
    String message = 'Subuh batal ditandai',
    String action = 'Urungkan',
    bool hasButton = true,
    Duration duration = const Duration(seconds: 4),
    String language = 'id',
    ThemeData? theme,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: phoneTheme(theme ?? AppTheme.lightTheme),
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showActionMessage(
                context,
                message: message,
                actionLabel: action,
                onAction: hasButton ? () => undone++ : null,
                duration: duration,
              ),
              child: const Text('Show'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
  }

  Finder message() => find.byType(SnackBar);

  Future<void> wait(WidgetTester tester, Duration time) async {
    await tester.pump(time);
    await tester.pumpAndSettle();
  }

  testWidgets('it leaves by itself after four seconds', (tester) async {
    await show(tester);
    expect(find.byIcon(Icons.close), findsNothing);
    await wait(tester, const Duration(seconds: 3));
    expect(message(), findsOneWidget);
    await wait(tester, const Duration(seconds: 2));
    expect(message(), findsNothing);
  });

  testWidgets('with a screen reader it waits for the button', (tester) async {
    useScreenReader(tester);
    await show(tester);
    await wait(tester, const Duration(minutes: 5));
    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(message(), findsNothing);
  });

  testWidgets('with a screen reader it can be closed', (tester) async {
    useScreenReader(tester);
    await show(tester);
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(message(), findsNothing);
    expect(undone, 0);
  });

  testWidgets('without a button it leaves, screen reader or not', (
    tester,
  ) async {
    useScreenReader(tester);
    await askPhone(tester, () => 30000);
    await show(tester, hasButton: false);
    expect(find.text('Urungkan'), findsNothing);
    await wait(tester, const Duration(seconds: 5));
    expect(message(), findsNothing);
  });

  testWidgets("it follows Android's time to take action", (tester) async {
    await askPhone(tester, () => 30000);
    await show(tester);
    await wait(tester, const Duration(seconds: 28));
    expect(message(), findsOneWidget);
    await wait(tester, const Duration(seconds: 3));
    expect(message(), findsNothing);
  });

  testWidgets('a shorter time or no answer changes nothing', (tester) async {
    await askPhone(tester, () => 1000);
    expect(
      TimeToAct.of(const Duration(seconds: 4)),
      const Duration(seconds: 4),
    );
    await askPhone(tester, () => throw PlatformException(code: 'none'));
    expect(
      TimeToAct.of(const Duration(seconds: 6)),
      const Duration(seconds: 6),
    );
  });

  for (final (language, text, action) in [
    (
      'id',
      'Lokasi tidak dapat dideteksi. Pastikan GPS aktif, atau pilih kota '
          'secara manual.',
      'Pilih Manual',
    ),
    (
      'en',
      'Your location could not be detected. Turn on GPS or choose a city '
          'manually.',
      'Choose Manually',
    ),
  ]) {
    for (final (name, theme) in [
      ('light', AppTheme.lightTheme),
      ('dark', AppTheme.darkTheme),
    ]) {
      testWidgets('the longest one fits with its cross ($language, $name)', (
        tester,
      ) async {
        useScreenReader(tester);
        await show(
          tester,
          message: text,
          action: action,
          language: language,
          theme: theme,
          textScale: 1.5,
        );
        expect(tester.takeException(), isNull);
        expect(cutTexts(tester), isEmpty);
        expect(spokenFaults(tester), isEmpty);
        expect(
          await faintTexts(tester, within: find.byIcon(Icons.close)),
          isEmpty,
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      });
    }
  }

  test('every message with a button is shown this way', () {
    final others = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('action_message.dart') &&
            file.readAsStringSync().contains('SnackBarAction('))
          file.path,
    ];
    expect(others, isEmpty);
  });
}
