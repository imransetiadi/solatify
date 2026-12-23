import 'package:flutter/material.dart';
import 'package:solatify/core/theme/theme.dart';

class IslamicGeometricPattern extends StatelessWidget {
  const IslamicGeometricPattern({
    super.key,
    this.opacity = 0.05,
    this.color,
    this.strokeWidth = 1.0,
  });
  final double opacity;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final themeColor =
        color ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppTheme.darkModeText
            : AppTheme.textDark);

    return Opacity(
      opacity: opacity,
      child: CustomPaint(
        painter: _GeometricPainter(themeColor, strokeWidth),
        child: Container(),
      ),
    );
  }
}

class _GeometricPainter extends CustomPainter {
  _GeometricPainter(this.color, this.strokeWidth);
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    const spacing = 60.0;
    for (double i = -spacing; i < size.width + spacing; i += spacing) {
      for (double j = -spacing; j < size.height + spacing; j += spacing) {
        _drawPatternUnit(canvas, Offset(i, j), spacing, paint);
      }
    }
  }

  void _drawPatternUnit(
    Canvas canvas,
    Offset center,
    double size,
    Paint paint,
  ) {
    final path = Path();
    final half = size / 2;

    // Simple geometric Islamic star pattern logic
    path.moveTo(center.dx, center.dy - half);
    path.lineTo(center.dx + half, center.dy);
    path.lineTo(center.dx, center.dy + half);
    path.lineTo(center.dx - half, center.dy);
    path.close();

    path.moveTo(center.dx - half * 0.7, center.dy - half * 0.7);
    path.lineTo(center.dx + half * 0.7, center.dy - half * 0.7);
    path.lineTo(center.dx + half * 0.7, center.dy + half * 0.7);
    path.lineTo(center.dx - half * 0.7, center.dy + half * 0.7);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class IslamicBackground extends StatelessWidget {
  const IslamicBackground({
    super.key,
    required this.child,
    this.showPattern = false,
  });
  final Widget child;
  final bool showPattern;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkBg : AppTheme.lightBg,
      ),
      child: Stack(
        children: [
          if (showPattern)
            Positioned.fill(
              child: IslamicGeometricPattern(
                color: isDark ? AppTheme.darkModeText : colorScheme.secondary,
                opacity: isDark ? 0.015 : 0.02,
              ),
            ),
          child,
        ],
      ),
    );
  }
}
