import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/mosque/data/mosque_search_utils.dart';

const double _mapHeight = 150;

/// A small north-up map of the nearest mosques around the user.
class MosqueAreaMapCard extends StatelessWidget {
  const MosqueAreaMapCard({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.mosques,
    required this.primary,
    required this.textColor,
    required this.mutedColor,
    required this.isEnglish,
  });

  final double? latitude;
  final double? longitude;
  final List<MosqueItem> mosques;
  final Color primary;
  final Color textColor;
  final Color mutedColor;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final visibleMosques = mosques.take(12).toList(growable: false);
    final waiting = latitude == null || longitude == null;

    return GlassContainer(
      borderRadius: SolatifyRadius.lg,
      padding: SolatifySpacing.compactCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.map_outlined, color: primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isEnglish ? 'Area Map' : 'Peta Area',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: SolatifyType.cardTitle,
                  ),
                ),
              ),
              Text(
                isEnglish
                    ? '${visibleMosques.length} pins'
                    : '${visibleMosques.length} titik',
                style: TextStyle(
                  color: mutedColor,
                  fontSize: SolatifyType.caption,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = waiting
                  ? null
                  : MosqueMapScale.fit(
                      latitude: latitude!,
                      longitude: longitude!,
                      mosques: visibleMosques,
                      size: Size(constraints.maxWidth, _mapHeight),
                    );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    image: true,
                    label: waiting
                        ? (isEnglish
                              ? 'Waiting for location'
                              : 'Menunggu lokasi')
                        : (isEnglish
                              ? 'Area map with ${visibleMosques.length} nearby mosques around your location'
                              : 'Peta area dengan ${visibleMosques.length} masjid di sekitar lokasi Anda'),
                    child: ClipRRect(
                      borderRadius: SolatifyRadius.compactCard,
                      child: CustomPaint(
                        size: Size(constraints.maxWidth, _mapHeight),
                        painter: _AreaMapPainter(
                          scale: scale,
                          mosques: visibleMosques,
                          primary: primary,
                          muted: mutedColor,
                          userColor: SolatifyColors.accent(context),
                          ringColor: SolatifyColors.softSurface(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: SolatifySpacing.xs),
                  // Under the map, so it never covers a mosque.
                  Text(
                    scale == null
                        ? (isEnglish
                              ? 'Waiting for location...'
                              : 'Menunggu lokasi...')
                        : (isEnglish
                              ? 'North is up · outer circle ${scale.ringLabel}'
                              : 'Utara di atas · lingkaran luar ${scale.ringLabel}'),
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: SolatifyType.eyebrow,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// How the map fits the mosques: one scale for both directions, so a mosque
/// lies in its true direction, as large as the farthest mosque allows.
@immutable
class MosqueMapScale {
  const MosqueMapScale._({
    required this.latitude,
    required this.longitude,
    required this.pixelsPerMeter,
    required this.ringMeters,
  });

  factory MosqueMapScale.fit({
    required double latitude,
    required double longitude,
    required List<MosqueItem> mosques,
    required Size size,
  }) {
    final halfWidth = size.width / 2 - _edge;
    final halfHeight = size.height / 2 - _edge;
    // Do not zoom in further than 100 m from the middle to the edge.
    var pixelsPerMeter = halfHeight / 100;
    for (final mosque in mosques) {
      final meters = _metersFrom(latitude, longitude, mosque);
      if (meters.dx != 0) {
        pixelsPerMeter = math.min(pixelsPerMeter, halfWidth / meters.dx.abs());
      }
      if (meters.dy != 0) {
        pixelsPerMeter = math.min(pixelsPerMeter, halfHeight / meters.dy.abs());
      }
    }
    return MosqueMapScale._(
      latitude: latitude,
      longitude: longitude,
      pixelsPerMeter: pixelsPerMeter,
      ringMeters: _ringSizes.lastWhere(
        (ring) => ring * pixelsPerMeter <= halfHeight,
        orElse: () => _ringSizes.first,
      ),
    );
  }

  /// Room for a whole marker at the edge of the map.
  static const double _edge = 10;
  static const _ringSizes = [50, 100, 250, 500, 1000, 2000, 5000, 10000, 20000];

  final double latitude;
  final double longitude;
  final double pixelsPerMeter;

  /// Radius of the circle that shows the distance.
  final int ringMeters;

  String get ringLabel =>
      ringMeters < 1000 ? '$ringMeters m' : '${ringMeters ~/ 1000} km';

  /// From the user, in the middle of the map, to [mosque].
  Offset offsetOf(MosqueItem mosque) {
    final meters = _metersFrom(latitude, longitude, mosque);
    return Offset(meters.dx * pixelsPerMeter, -meters.dy * pixelsPerMeter);
  }

  /// Metres to the east (dx) and to the north (dy).
  static Offset _metersFrom(
    double latitude,
    double longitude,
    MosqueItem mosque,
  ) {
    const metersPerDegree = 111320.0;
    // Across the 180th meridian the short way round.
    final degreesEast = (mosque.longitude - longitude + 540) % 360 - 180;
    return Offset(
      degreesEast * metersPerDegree * math.cos(latitude * math.pi / 180),
      (mosque.latitude - latitude) * metersPerDegree,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MosqueMapScale &&
      latitude == other.latitude &&
      longitude == other.longitude &&
      pixelsPerMeter == other.pixelsPerMeter;

  @override
  int get hashCode => Object.hash(latitude, longitude, pixelsPerMeter);
}

class _AreaMapPainter extends CustomPainter {
  const _AreaMapPainter({
    required this.scale,
    required this.mosques,
    required this.primary,
    required this.muted,
    required this.userColor,
    required this.ringColor,
  });

  /// Null while there is no location yet.
  final MosqueMapScale? scale;
  final List<MosqueItem> mosques;
  final Color primary;
  final Color muted;
  final Color userColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()..color = primary.withValues(alpha: 0.08);
    final gridPaint = Paint()
      ..color = muted.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    final radiusPaint = Paint()
      ..color = primary.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final markerPaint = Paint()..color = primary;
    final userPaint = Paint()..color = userColor;
    final ringPaint = Paint()..color = ringColor;

    canvas.drawRect(Offset.zero & size, backgroundPaint);

    for (var i = 1; i < 4; i++) {
      final x = size.width * i / 4;
      final y = size.height * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final center = Offset(size.width / 2, size.height / 2);
    final scale = this.scale;
    if (scale == null) {
      _drawUserMarker(canvas, center, userPaint, ringPaint);
      return;
    }

    final ringRadius = scale.ringMeters * scale.pixelsPerMeter;
    canvas.drawCircle(center, ringRadius, radiusPaint);
    canvas.drawCircle(center, ringRadius / 2, radiusPaint);

    for (final mosque in mosques) {
      final point = center + scale.offsetOf(mosque);
      canvas.drawCircle(point, 5, ringPaint);
      canvas.drawCircle(point, 3.5, markerPaint);
    }

    _drawUserMarker(canvas, center, userPaint, ringPaint);
  }

  void _drawUserMarker(
    Canvas canvas,
    Offset center,
    Paint userPaint,
    Paint ringPaint,
  ) {
    canvas.drawCircle(center, 8, ringPaint);
    canvas.drawCircle(center, 5, userPaint);
  }

  @override
  bool shouldRepaint(_AreaMapPainter oldDelegate) {
    return scale != oldDelegate.scale ||
        mosques != oldDelegate.mosques ||
        primary != oldDelegate.primary ||
        muted != oldDelegate.muted ||
        userColor != oldDelegate.userColor ||
        ringColor != oldDelegate.ringColor;
  }
}
