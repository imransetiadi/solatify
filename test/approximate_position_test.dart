import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/core/utils/approximate_position.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/mosque/data/mosque_remote_data_source.dart';

// A position as a phone gives it, in Jakarta.
const _latitude = -6.2088374;
const _longitude = 106.8456129;

void main() {
  test('the rounded position is at most about 80 m away', () {
    expect(approximateDegrees(_latitude), -6.209);
    expect(approximateDegrees(_longitude), 106.846);

    // The worst case: half a step in both directions on the equator.
    final meters = Geolocator.distanceBetween(
      0.0005,
      0.0005,
      approximateDegrees(0.0005),
      approximateDegrees(0.0005),
    );
    expect(meters, lessThan(80));
  });

  test('no mosque service gets the exact position', () async {
    final sent = <http.Request>[];
    final client = MockClient((request) async {
      sent.add(request);
      if (request.method == 'GET') return http.Response('down', 503);
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'id': 9,
              'lat': -6.2098374,
              'lon': _longitude,
              'tags': {'name': 'Masjid A'},
            },
          ],
        }),
        200,
      );
    });

    final mosques = await MosqueRemoteDataSource(
      client: client,
    ).searchNearby(latitude: _latitude, longitude: _longitude);

    expect(sent.where((r) => r.method == 'GET'), isNotEmpty);
    expect(sent.where((r) => r.method == 'POST'), isNotEmpty);
    for (final request in sent) {
      final text =
          '${Uri.decodeFull('${request.url}')} '
          '${Uri.decodeQueryComponent(request.body)}';
      expect(text, contains('-6.209'));
      expect(text, contains('106.846'));
      expect(text, isNot(contains('6.2088')));
      expect(text, isNot(contains('106.8456')));
    }

    // The distance still starts from the exact position: 0.001 degrees.
    expect(mosques.single.distanceInMeters, closeTo(111, 1));
  });

  test('the geocoder of the phone gets the rounded position', () async {
    (double, double)? sent;
    final place = await LocationService.geocode(
      _latitude,
      _longitude,
      lookUp: (latitude, longitude) async {
        sent = (latitude, longitude);
        return const [Placemark(locality: 'Jakarta', country: 'Indonesia')];
      },
    );

    expect(sent, (-6.209, 106.846));
    expect(place, (city: 'Jakarta', country: 'Indonesia'));
  });
}
