import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/widgets/keyboard_pan.dart';

/// Every text field of the app with the keyboard open is in
/// keyboard_open_test.dart; this is about when and how far the window moves.
void main() {
  const sideways = Size(740, 360);
  const statusBar = 24.0;
  const keyboard = 230.0;

  Future<void> show(
    WidgetTester tester,
    Widget page, {
    Size size = sideways,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: statusBar);
    tester.view.viewPadding = const FakeViewPadding(top: statusBar);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => KeyboardPan(child: child!),
        home: page,
      ),
    );
  }

  Future<void> openKeyboard(WidgetTester tester, Finder field) async {
    await tester.showKeyboard(field);
    // As Android does it: in steps.
    for (final height in [60.0, 150.0, keyboard]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pumpAndSettle();
  }

  Future<void> closeKeyboard(WidgetTester tester) async {
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
  }

  Widget page({List<double> fieldsAt = const [200]}) => Scaffold(
    body: Stack(
      children: [
        const Positioned(top: 30, left: 0, child: Text('title')),
        for (final top in fieldsAt)
          Positioned(
            top: top,
            left: 0,
            width: 300,
            child: TextField(key: ValueKey(top)),
          ),
      ],
    ),
  );

  double top(WidgetTester tester, Finder finder) =>
      tester.getTopLeft(finder).dy;

  testWidgets('sideways the field moves to the top and back', (tester) async {
    await show(tester, page());
    final field = find.byType(TextField);
    expect(top(tester, field), 200);

    await openKeyboard(tester, field);
    expect(top(tester, field), statusBar + 8);
    await tester.enterText(field, 'abc');
    expect(find.text('abc').hitTestable(), findsOneWidget);

    await closeKeyboard(tester);
    expect(top(tester, field), 200);
    expect(find.text('abc'), findsOneWidget);
  });

  testWidgets('a field that already is at the top stays', (tester) async {
    await show(tester, page(fieldsAt: [26]));
    await openKeyboard(tester, find.byType(TextField));
    expect(top(tester, find.byType(TextField)), 26);
  });

  testWidgets('no gap opens above the keyboard', (tester) async {
    await show(tester, page(fieldsAt: [310]));
    await openKeyboard(tester, find.byType(TextField));
    expect(top(tester, find.byType(TextField)), 310 - keyboard);
    expect(
      tester.getBottomLeft(find.byType(Scaffold)).dy,
      sideways.height - keyboard,
    );
  });

  testWidgets('follows the focus to the next field', (tester) async {
    await show(tester, page(fieldsAt: [100, 200]));
    await openKeyboard(tester, find.byKey(const ValueKey(100.0)));
    expect(top(tester, find.byKey(const ValueKey(100.0))), statusBar + 8);
    await tester.showKeyboard(find.byKey(const ValueKey(200.0)));
    await tester.pumpAndSettle();
    expect(top(tester, find.byKey(const ValueKey(200.0))), statusBar + 8);
  });

  testWidgets('a dragged page follows the finger', (tester) async {
    await show(
      tester,
      Scaffold(
        body: ListView(
          children: const [
            SizedBox(height: 150),
            TextField(),
            SizedBox(height: 900),
          ],
        ),
      ),
    );
    final field = find.byType(TextField);
    await openKeyboard(tester, field);
    expect(top(tester, field), statusBar + 8);
    await tester.timedDragFrom(
      const Offset(500, 100),
      const Offset(0, -40),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(top(tester, field), lessThan(0));
  });

  testWidgets('upright the page itself makes room', (tester) async {
    late MediaQueryData seen;
    await show(
      tester,
      Builder(
        builder: (context) {
          seen = MediaQuery.of(context);
          return page();
        },
      ),
      size: const Size(360, 640),
    );
    await openKeyboard(tester, find.byType(TextField));
    expect(top(tester, find.byType(TextField)), 200);
    expect(seen.viewInsets.bottom, keyboard);
  });
}
