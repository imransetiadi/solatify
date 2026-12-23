import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every text and icon on the screen that stands out too little from what is
/// behind it, measured on the picture that was painted.
///
/// Flutter's own `textContrastGuideline` looks texts up by their semantic
/// label, so it passes over all that is read out as part of a row or a card.
Future<List<String>> faintTexts(WidgetTester tester, {Finder? within}) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  late final ui.Image image;
  late final List<int> bytes;
  await tester.binding.runAsync(() async {
    image = await layer.toImage(view.paintBounds);
    final data = await image.toByteData();
    bytes = data!.buffer.asUint8List();
  });
  final width = image.width;
  final height = image.height;
  image.dispose();
  final screen = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

  final found = <String>[];
  final texts = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  for (final element in texts.evaluate()) {
    // Faint on purpose: what is switched off.
    final faded = element.findAncestorWidgetOfExactType<Opacity>();
    if (faded != null && faded.opacity < 1) continue;
    var isOff = false;
    element.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      if (widget is ButtonStyleButton) isOff = !widget.enabled;
      return !isOff && widget is! ButtonStyleButton;
    });
    if (isOff) continue;
    final paragraph = element.renderObject! as RenderParagraph;
    if (!paragraph.hasSize || paragraph.size.isEmpty) continue;
    final text = paragraph.text.toPlainText();
    final style = paragraph.text.style;
    // Icons are drawn as letters too; for them 3:1 is enough.
    final isIcon = style?.fontFamily?.contains('Icons') ?? false;
    if (text.trim().isEmpty && !isIcon) continue;

    final box = MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      Offset.zero & paragraph.size,
    );
    if (!screen.contains(box.topLeft) || !screen.contains(box.bottomRight)) {
      continue;
    }

    // What is behind the text is seen just around it, and the text is the most
    // frequent other colour inside. The edges of letters are blends of both.
    final around = <int, int>{}, inside = <int, int>{};
    final outer = box.inflate(3);
    for (var y = outer.top.floor(); y < outer.bottom.ceil(); y++) {
      for (var x = outer.left.floor(); x < outer.right.ceil(); x++) {
        if (x < 0 || y < 0 || x >= width || y >= height) continue;
        final i = (y * width + x) * 4;
        final colour = bytes[i] << 16 | bytes[i + 1] << 8 | bytes[i + 2];
        final counts = box.contains(Offset(x + 0.5, y + 0.5)) ? inside : around;
        counts[colour] = (counts[colour] ?? 0) + 1;
      }
    }
    int? most(Map<int, int> counts) => counts.isEmpty
        ? null
        : counts.keys.reduce((a, b) => counts[a]! >= counts[b]! ? a : b);
    final back = most(around);
    if (back == null) continue;
    inside.removeWhere((colour, _) => _contrast(colour, back) < 1.03);
    // The lines of an icon are so thin that most of its pixels are blends.
    final front = isIcon
        ? Color.alphaBlend(style!.color!, Color(0xFF000000 | back)).toARGB32() &
              0xFFFFFF
        : most(inside);
    if (front == null) continue;
    final contrast = _contrast(front, back);
    final size = (style?.fontSize ?? 14);
    final bold = (style?.fontWeight?.value ?? 400) >= 700;
    final needed = isIcon || size >= 24 || (bold && size >= 18.66) ? 3.0 : 4.5;
    if (contrast < needed - 0.01) {
      found.add(
        '${isIcon ? 'icon ${text.runes.first.toRadixString(16)}' : '"${text.length > 50 ? text.substring(0, 50) : text}"'} '
        '${contrast.toStringAsFixed(2)}:1 at $size '
        '(${front.toRadixString(16)} on ${back.toRadixString(16)})',
      );
    }
  }
  return found;
}

double _contrast(int a, int b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

double _luminance(int rgb) => Color(0xFF000000 | rgb).computeLuminance();
