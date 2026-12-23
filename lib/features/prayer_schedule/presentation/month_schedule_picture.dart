import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:solatify/core/theme/arabic_font.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/prayer_schedule/presentation/month_schedule_table.dart';

/// Width of the picture in pixels: sharp on a phone and on an A4 sheet.
const double _width = 1240;
const double _margin = 56;
const double _rowHeight = 50;
const double _headerHeight = 60;
const double _gap = 28;

/// Draws [table] as a PNG, always dark on white so that it can be printed.
/// [fontFamily] is the one of the app: without it the web takes the Arabic one.
Future<Uint8List> drawMonthSchedule({
  required MonthScheduleTable table,
  required String heading,
  String? fontFamily,
}) async {
  const contentWidth = _width - 2 * _margin;
  final texts = <TextPainter>[];
  TextPainter text(
    String value, {
    required double size,
    FontWeight weight = FontWeight.w400,
    Color color = AppTheme.textDark,
    double maxWidth = contentWidth,
    int? maxLines,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: 1.3,
          fontFamily: fontFamily,
          fontFamilyFallback: interfaceFontFallback,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    )..layout(maxWidth: maxWidth);
    texts.add(painter);
    return painter;
  }

  final top = [
    text(heading, size: 30, weight: FontWeight.w600, color: AppTheme.textMuted),
    text(table.title, size: 58, weight: FontWeight.w800),
    text(table.subtitle, size: 30, color: AppTheme.textMuted),
    text(table.place, size: 34, weight: FontWeight.w600, maxLines: 2),
  ];
  final notes = [
    for (final note in table.notes)
      text(note, size: 25, color: AppTheme.textMuted),
  ];
  double heightOf(List<TextPainter> lines) =>
      lines.fold(0, (sum, line) => sum + line.height + 6);

  final height =
      _margin +
      heightOf(top) +
      _gap +
      _headerHeight +
      table.rows.length * _rowHeight +
      _gap +
      heightOf(notes) +
      _margin;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      Rect.fromLTWH(0, 0, _width, height),
      Paint()..color = const Color(0xFFFFFFFF),
    );

  var y = _margin;
  void paintLines(List<TextPainter> lines) {
    for (final line in lines) {
      line.paint(canvas, Offset(_margin, y));
      y += line.height + 6;
    }
  }

  paintLines(top);
  y += _gap;

  final widths = table.columnWidths(contentWidth);
  void paintRow(
    List<String> cells, {
    required double rowHeight,
    required Color color,
    required bool isHeader,
  }) {
    var x = _margin;
    for (final (index, cell) in cells.indexed) {
      final painter = text(
        cell,
        size: isHeader ? 26 : 28,
        weight: isHeader || index == 0 ? FontWeight.w700 : FontWeight.w400,
        color: color,
        maxWidth: double.infinity,
        maxLines: 1,
      );
      // A long name, such as "Maghrib", gets smaller instead of being cut.
      final scale = math.min(1, (widths[index] - 8) / painter.width).toDouble();
      canvas
        ..save()
        ..translate(
          x + (widths[index] - painter.width * scale) / 2,
          y + (rowHeight - painter.height * scale) / 2,
        )
        ..scale(scale);
      painter.paint(canvas, Offset.zero);
      canvas.restore();
      x += widths[index];
    }
  }

  canvas.drawRect(
    Rect.fromLTWH(_margin, y, contentWidth, _headerHeight),
    Paint()..color = AppTheme.islamicGreen,
  );
  paintRow(
    table.columns,
    rowHeight: _headerHeight,
    color: const Color(0xFFFFFFFF),
    isHeader: true,
  );
  y += _headerHeight;

  final line = Paint()
    ..color = AppTheme.lightBorder
    ..strokeWidth = 1.5;
  for (final row in table.rows) {
    if (row.date.weekday == DateTime.friday) {
      canvas.drawRect(
        Rect.fromLTWH(_margin, y, contentWidth, _rowHeight),
        Paint()..color = AppTheme.lightSurface,
      );
    }
    paintRow(
      row.cells,
      rowHeight: _rowHeight,
      color: AppTheme.textDark,
      isHeader: false,
    );
    y += _rowHeight;
    canvas.drawLine(Offset(_margin, y), Offset(_width - _margin, y), line);
  }
  y += _gap;
  paintLines(notes);

  final picture = recorder.endRecording();
  final image = await picture.toImage(_width.round(), height.ceil());
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
    for (final painter in texts) {
      painter.dispose();
    }
  }
}
