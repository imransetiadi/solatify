import 'package:flutter_test/flutter_test.dart';

import '../tool/indonesian_regions.dart';

void main() {
  void check(
    String english,
    String indonesian, {
    String country = 'XX',
    String? geoNames,
  }) => expect(
    indonesianRegion(english, country: country, geoNames: geoNames),
    indonesian,
  );

  test('a name without English words stays, whatever GeoNames has', () {
    check('Osaka', 'Osaka', geoNames: 'Prefektur Osaka');
  });

  test('GeoNames comes first, unless its name is not Indonesian', () {
    check(
      'Red Sea',
      'Kegubernuran Laut Merah',
      geoNames: 'Kegubernuran Laut Merah',
    );
    check('Central Darfur', 'Darfur Tengah', geoNames: 'Central Darfur');
    check('Soroca District', 'Distrik Soroca', geoNames: 'Raionul Soroca');
  });

  test('a wrong name of GeoNames is corrected', () {
    check(
      'Sidi Bouzid Governorate',
      'Kegubernuran Sidi Bouzid',
      country: 'TN',
      geoNames: 'Kegubernuran Sidi Bou Said',
    );
  });

  test('by rule the kind comes first and the direction last', () {
    check('Mandera County', 'County Mandera');
    check('Municipality of Kranj', 'Kotamadya Kranj');
    check('Northern Ari Atoll', 'Atol Ari Utara');
    check('Pemba South', 'Pemba Selatan');
    check('North Western Province', 'Provinsi Barat Laut');
    check('Northern', 'Wilayah Utara');
    check('Al-Qassim Region', 'Provinsi Al-Qassim', country: 'SA');
    check('West Bengal', 'Benggala Barat');
  });

  test('a name that no rule is sure of stays', () {
    check('New York', 'New York');
    check('Upper West', 'Upper West');
    check('North Bank', 'North Bank');
    check('East Berbice-Corentyne', 'East Berbice-Corentyne');
  });
}
