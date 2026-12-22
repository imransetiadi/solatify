import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/mosque/data/mosque_search_utils.dart';
import 'package:solatify/features/mosque/presentation/widgets/mosque_area_map.dart';

const _latitude = -6.2088;
const _longitude = 106.8456;
const _size = Size(320, 150);

/// A mosque so many metres to the east and north of the user.
MosqueItem _mosque(double east, double north, {double longitude = _longitude}) {
  return MosqueItem(
    id: '$east,$north',
    name: 'Masjid',
    address: '',
    latitude: _latitude + north / 111320,
    longitude:
        longitude + east / (111320 * math.cos(_latitude * math.pi / 180)),
    distanceInMeters: math.sqrt(east * east + north * north),
    sourceType: 'test',
  );
}

MosqueMapScale _fit(List<MosqueItem> mosques) => MosqueMapScale.fit(
  latitude: _latitude,
  longitude: _longitude,
  mosques: mosques,
  size: _size,
);

void main() {
  test('a mosque lies in its true direction', () {
    final northEast = _mosque(400, 400);
    final offset = _fit([northEast]).offsetOf(northEast);
    // 45 degrees: as far to the right as up, on a map that is wider than high.
    expect(offset.dx, greaterThan(0));
    expect(offset.dx, closeTo(-offset.dy, 0.5));
  });

  test('the farthest mosque decides the scale and stays on the map', () {
    final near = [_mosque(120, 60), _mosque(-300, 150)];
    final far = _mosque(900, -2400);
    final close = _fit(near);
    final wide = _fit([...near, far]);
    expect(close.pixelsPerMeter, greaterThan(wide.pixelsPerMeter * 5));
    for (final mosque in [...near, far]) {
      final offset = wide.offsetOf(mosque);
      expect(offset.dx.abs(), lessThanOrEqualTo(_size.width / 2 - 9.9));
      expect(offset.dy.abs(), lessThanOrEqualTo(_size.height / 2 - 9.9));
    }
  });

  test('the circle is a round distance that fits on the map', () {
    expect(_fit([_mosque(0, 600)]).ringLabel, '500 m');
    expect(_fit([_mosque(0, 2400)]).ringLabel, '2 km');
    // Next to the mosque, or none found: not zoomed in without limit.
    expect(_fit([_mosque(0, 3)]).ringLabel, '100 m');
    expect(_fit(const []).ringLabel, '100 m');
  });

  test('works across the 180th meridian', () {
    final scale = MosqueMapScale.fit(
      latitude: _latitude,
      longitude: 179.999,
      mosques: [_mosque(0, 0, longitude: -179.999)],
      size: _size,
    );
    final offset = scale.offsetOf(_mosque(0, 0, longitude: -179.999));
    expect(offset.dx, greaterThan(0));
    expect(scale.ringMeters, lessThanOrEqualTo(250));
  });

  testWidgets('says which way is up and how far the circle is', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MosqueAreaMapCard(
            latitude: _latitude,
            longitude: _longitude,
            mosques: [_mosque(0, 600)],
            primary: Colors.green,
            textColor: Colors.black,
            mutedColor: Colors.grey,
            isEnglish: false,
          ),
        ),
      ),
    );
    expect(find.text('Utara di atas · lingkaran luar 500 m'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
