import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

void main() {
  testWidgets('a child can come back several times within the fade', (
    tester,
  ) async {
    Future<void> show(bool playing) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AnimatedSwitcher(
            duration: SolatifyMotion.medium,
            transitionBuilder: SolatifyMotion.fade,
            child: Icon(
              playing ? Icons.pause : Icons.play_arrow,
              key: ValueKey(playing),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
    }

    for (var i = 0; i < 4; i++) {
      await show(i.isOdd);
    }
    await tester.pumpAndSettle();
    expect(find.byType(Icon), findsOneWidget);
    expect(find.byIcon(Icons.pause), findsOneWidget);
  });

  test('no AnimatedSwitcher uses the default transition of Flutter', () {
    final withDefault = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final match in 'AnimatedSwitcher('.allMatches(source)) {
        final child = source.indexOf('child:', match.end);
        if (!source
            .substring(match.end, child)
            .contains('transitionBuilder:')) {
          final line = '\n'.allMatches(source.substring(0, match.start)).length;
          withDefault.add('${file.path}:${line + 1}');
        }
      }
    }
    expect(
      withDefault,
      isEmpty,
      reason: 'Use SolatifyMotion.fade, see the comment there',
    );
  });
}
