import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';

/// WCAG 2.x contrast ratio between two opaque colors.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// WCAG AA: 4.5:1 for normal text, 3:1 for icons and other UI parts.
const double _textMinimum = 4.5;
const double _decorativeMinimum = 3.0;

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('$mode theme colors meet WCAG AA contrast', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
        ),
      );

      final page = dark ? Colors.black : Colors.white;
      final backgrounds = {
        'background': SolatifyColors.background(ctx),
        'softSurface': SolatifyColors.softSurface(ctx),
        'raisedSurface': SolatifyColors.raisedSurface(ctx),
        'card': Theme.of(ctx).colorScheme.surface,
      };
      final textColors = {
        'text': SolatifyColors.text(ctx),
        'muted': SolatifyColors.muted(ctx),
        'success': SolatifyColors.success(ctx),
        'warning': SolatifyColors.warning(ctx),
        if (!dark) 'accent': SolatifyColors.accent(ctx),
        if (!dark) 'error': SolatifyColors.error(ctx),
      };

      final failures = <String>[];
      void check(String name, Color fg, Color bg, double minimum) {
        final solidBg = Color.alphaBlend(bg, page);
        final ratio = contrastRatio(Color.alphaBlend(fg, solidBg), solidBg);
        if (ratio < minimum) {
          failures.add('$name ${ratio.toStringAsFixed(2)} < $minimum');
        }
      }

      for (final bg in backgrounds.entries) {
        for (final fg in textColors.entries) {
          check('${fg.key} on ${bg.key}', fg.value, bg.value, _textMinimum);
        }
        // Hints and decorative icons only.
        check(
          'subtle on ${bg.key}',
          SolatifyColors.subtle(ctx),
          bg.value,
          _decorativeMinimum,
        );
      }
      if (!dark) {
        check(
          'onAccent on accent',
          SolatifyColors.onAccent(ctx),
          SolatifyColors.accent(ctx),
          _textMinimum,
        );
      }

      expect(failures, isEmpty);
    });
  }
}
