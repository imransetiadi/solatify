import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/utils/approximate_position.dart';

class OfflineCity {
  const OfflineCity({
    required this.name,
    required this.country,
    required this.latitude,
    required this.longitude,
    this.timezoneName,
  });
  final String name;
  final String country;
  final double latitude;
  final double longitude;

  /// Null means: work it out from [country] and the coordinates.
  final String? timezoneName;
}

class LocationService {
  // Offline fallback cities covering all Indonesian provinces plus major
  // cities of Muslim-majority countries and of large Muslim communities.
  static const List<OfflineCity> defaultCities = [
    OfflineCity(
      name: 'Banda Aceh',
      country: 'Aceh, Indonesia',
      latitude: 5.5483,
      longitude: 95.3238,
    ),
    OfflineCity(
      name: 'Langsa',
      country: 'Aceh, Indonesia',
      latitude: 4.4683,
      longitude: 97.9683,
    ),
    OfflineCity(
      name: 'Lhokseumawe',
      country: 'Aceh, Indonesia',
      latitude: 5.1801,
      longitude: 97.1507,
    ),
    OfflineCity(
      name: 'Medan',
      country: 'Sumatera Utara, Indonesia',
      latitude: 3.5952,
      longitude: 98.6722,
    ),
    OfflineCity(
      name: 'Binjai',
      country: 'Sumatera Utara, Indonesia',
      latitude: 3.6001,
      longitude: 98.4854,
    ),
    OfflineCity(
      name: 'Pematangsiantar',
      country: 'Sumatera Utara, Indonesia',
      latitude: 2.9595,
      longitude: 99.0687,
    ),
    OfflineCity(
      name: 'Padang',
      country: 'Sumatera Barat, Indonesia',
      latitude: -0.9471,
      longitude: 100.4172,
    ),
    OfflineCity(
      name: 'Bukittinggi',
      country: 'Sumatera Barat, Indonesia',
      latitude: -0.3056,
      longitude: 100.3692,
    ),
    OfflineCity(
      name: 'Pekanbaru',
      country: 'Riau, Indonesia',
      latitude: 0.5071,
      longitude: 101.4478,
    ),
    OfflineCity(
      name: 'Dumai',
      country: 'Riau, Indonesia',
      latitude: 1.6666,
      longitude: 101.4002,
    ),
    OfflineCity(
      name: 'Tanjung Pinang',
      country: 'Kepulauan Riau, Indonesia',
      latitude: 0.9186,
      longitude: 104.4665,
    ),
    OfflineCity(
      name: 'Batam',
      country: 'Kepulauan Riau, Indonesia',
      latitude: 1.1301,
      longitude: 104.0529,
    ),
    OfflineCity(
      name: 'Jambi',
      country: 'Jambi, Indonesia',
      latitude: -1.6101,
      longitude: 103.6131,
    ),
    OfflineCity(
      name: 'Palembang',
      country: 'Sumatera Selatan, Indonesia',
      latitude: -2.9761,
      longitude: 104.7754,
    ),
    OfflineCity(
      name: 'Lubuklinggau',
      country: 'Sumatera Selatan, Indonesia',
      latitude: -3.2967,
      longitude: 102.8610,
    ),
    OfflineCity(
      name: 'Bengkulu',
      country: 'Bengkulu, Indonesia',
      latitude: -3.7928,
      longitude: 102.2608,
    ),
    OfflineCity(
      name: 'Bandar Lampung',
      country: 'Lampung, Indonesia',
      latitude: -5.3971,
      longitude: 105.2668,
    ),
    OfflineCity(
      name: 'Metro',
      country: 'Lampung, Indonesia',
      latitude: -5.1131,
      longitude: 105.3067,
    ),
    OfflineCity(
      name: 'Pangkalpinang',
      country: 'Kepulauan Bangka Belitung, Indonesia',
      latitude: -2.1316,
      longitude: 106.1169,
    ),
    OfflineCity(
      name: 'Jakarta',
      country: 'DKI Jakarta, Indonesia',
      latitude: -6.2088,
      longitude: 106.8456,
    ),
    OfflineCity(
      name: 'Jakarta Selatan',
      country: 'DKI Jakarta, Indonesia',
      latitude: -6.2615,
      longitude: 106.8106,
    ),
    OfflineCity(
      name: 'Jakarta Barat',
      country: 'DKI Jakarta, Indonesia',
      latitude: -6.1683,
      longitude: 106.7588,
    ),
    OfflineCity(
      name: 'Bandung',
      country: 'Jawa Barat, Indonesia',
      latitude: -6.9175,
      longitude: 107.6191,
    ),
    OfflineCity(
      name: 'Bekasi',
      country: 'Jawa Barat, Indonesia',
      latitude: -6.2383,
      longitude: 106.9756,
    ),
    OfflineCity(
      name: 'Bogor',
      country: 'Jawa Barat, Indonesia',
      latitude: -6.5956,
      longitude: 106.7892,
    ),
    OfflineCity(
      name: 'Depok',
      country: 'Jawa Barat, Indonesia',
      latitude: -6.4025,
      longitude: 106.7942,
    ),
    OfflineCity(
      name: 'Cimahi',
      country: 'Jawa Barat, Indonesia',
      latitude: -6.8722,
      longitude: 107.5425,
    ),
    OfflineCity(
      name: 'Cirebon',
      country: 'Jawa Barat, Indonesia',
      latitude: -6.7320,
      longitude: 108.5523,
    ),
    OfflineCity(
      name: 'Tasikmalaya',
      country: 'Jawa Barat, Indonesia',
      latitude: -7.3506,
      longitude: 108.2172,
    ),
    OfflineCity(
      name: 'Serang',
      country: 'Banten, Indonesia',
      latitude: -6.1200,
      longitude: 106.1503,
    ),
    OfflineCity(
      name: 'Tangerang',
      country: 'Banten, Indonesia',
      latitude: -6.1783,
      longitude: 106.6300,
    ),
    OfflineCity(
      name: 'Tangerang Selatan',
      country: 'Banten, Indonesia',
      latitude: -6.2889,
      longitude: 106.7181,
    ),
    OfflineCity(
      name: 'Cilegon',
      country: 'Banten, Indonesia',
      latitude: -6.0025,
      longitude: 106.0111,
    ),
    OfflineCity(
      name: 'Semarang',
      country: 'Jawa Tengah, Indonesia',
      latitude: -7.0051,
      longitude: 110.4381,
    ),
    OfflineCity(
      name: 'Surakarta',
      country: 'Jawa Tengah, Indonesia',
      latitude: -7.5755,
      longitude: 110.8243,
    ),
    OfflineCity(
      name: 'Magelang',
      country: 'Jawa Tengah, Indonesia',
      latitude: -7.4797,
      longitude: 110.2177,
    ),
    OfflineCity(
      name: 'Purwokerto',
      country: 'Jawa Tengah, Indonesia',
      latitude: -7.4243,
      longitude: 109.2396,
    ),
    OfflineCity(
      name: 'Tegal',
      country: 'Jawa Tengah, Indonesia',
      latitude: -6.8797,
      longitude: 109.1256,
    ),
    OfflineCity(
      name: 'Yogyakarta',
      country: 'DI Yogyakarta, Indonesia',
      latitude: -7.7956,
      longitude: 110.3695,
    ),
    OfflineCity(
      name: 'Sleman',
      country: 'DI Yogyakarta, Indonesia',
      latitude: -7.7162,
      longitude: 110.3350,
    ),
    OfflineCity(
      name: 'Bantul',
      country: 'DI Yogyakarta, Indonesia',
      latitude: -7.8881,
      longitude: 110.3285,
    ),
    OfflineCity(
      name: 'Surabaya',
      country: 'Jawa Timur, Indonesia',
      latitude: -7.2575,
      longitude: 112.7521,
    ),
    OfflineCity(
      name: 'Malang',
      country: 'Jawa Timur, Indonesia',
      latitude: -7.9666,
      longitude: 112.6326,
    ),
    OfflineCity(
      name: 'Kediri',
      country: 'Jawa Timur, Indonesia',
      latitude: -7.8480,
      longitude: 112.0178,
    ),
    OfflineCity(
      name: 'Madiun',
      country: 'Jawa Timur, Indonesia',
      latitude: -7.6298,
      longitude: 111.5239,
    ),
    OfflineCity(
      name: 'Jember',
      country: 'Jawa Timur, Indonesia',
      latitude: -8.1737,
      longitude: 113.6973,
    ),
    OfflineCity(
      name: 'Banyuwangi',
      country: 'Jawa Timur, Indonesia',
      latitude: -8.2192,
      longitude: 114.3691,
    ),
    OfflineCity(
      name: 'Denpasar',
      country: 'Bali, Indonesia',
      latitude: -8.6705,
      longitude: 115.2126,
    ),
    OfflineCity(
      name: 'Singaraja',
      country: 'Bali, Indonesia',
      latitude: -8.1120,
      longitude: 115.0882,
    ),
    OfflineCity(
      name: 'Mataram',
      country: 'Nusa Tenggara Barat, Indonesia',
      latitude: -8.5833,
      longitude: 116.1167,
    ),
    OfflineCity(
      name: 'Bima',
      country: 'Nusa Tenggara Barat, Indonesia',
      latitude: -8.4606,
      longitude: 118.7270,
    ),
    OfflineCity(
      name: 'Kupang',
      country: 'Nusa Tenggara Timur, Indonesia',
      latitude: -10.1772,
      longitude: 123.6070,
    ),
    OfflineCity(
      name: 'Ende',
      country: 'Nusa Tenggara Timur, Indonesia',
      latitude: -8.8432,
      longitude: 121.6623,
    ),
    OfflineCity(
      name: 'Pontianak',
      country: 'Kalimantan Barat, Indonesia',
      latitude: -0.0263,
      longitude: 109.3425,
    ),
    OfflineCity(
      name: 'Singkawang',
      country: 'Kalimantan Barat, Indonesia',
      latitude: 0.9093,
      longitude: 108.9846,
    ),
    OfflineCity(
      name: 'Palangkaraya',
      country: 'Kalimantan Tengah, Indonesia',
      latitude: -2.2161,
      longitude: 113.9137,
    ),
    OfflineCity(
      name: 'Sampit',
      country: 'Kalimantan Tengah, Indonesia',
      latitude: -2.5329,
      longitude: 112.9500,
    ),
    OfflineCity(
      name: 'Banjarmasin',
      country: 'Kalimantan Selatan, Indonesia',
      latitude: -3.3186,
      longitude: 114.5944,
    ),
    OfflineCity(
      name: 'Banjarbaru',
      country: 'Kalimantan Selatan, Indonesia',
      latitude: -3.4420,
      longitude: 114.8322,
    ),
    OfflineCity(
      name: 'Samarinda',
      country: 'Kalimantan Timur, Indonesia',
      latitude: -0.5022,
      longitude: 117.1536,
    ),
    OfflineCity(
      name: 'Balikpapan',
      country: 'Kalimantan Timur, Indonesia',
      latitude: -1.2654,
      longitude: 116.8312,
    ),
    OfflineCity(
      name: 'Bontang',
      country: 'Kalimantan Timur, Indonesia',
      latitude: 0.1333,
      longitude: 117.5000,
    ),
    OfflineCity(
      name: 'Tanjung Selor',
      country: 'Kalimantan Utara, Indonesia',
      latitude: 2.8375,
      longitude: 117.3653,
    ),
    OfflineCity(
      name: 'Tarakan',
      country: 'Kalimantan Utara, Indonesia',
      latitude: 3.3000,
      longitude: 117.6333,
    ),
    OfflineCity(
      name: 'Manado',
      country: 'Sulawesi Utara, Indonesia',
      latitude: 1.4748,
      longitude: 124.8421,
    ),
    OfflineCity(
      name: 'Bitung',
      country: 'Sulawesi Utara, Indonesia',
      latitude: 1.4404,
      longitude: 125.1217,
    ),
    OfflineCity(
      name: 'Gorontalo',
      country: 'Gorontalo, Indonesia',
      latitude: 0.5435,
      longitude: 123.0568,
    ),
    OfflineCity(
      name: 'Palu',
      country: 'Sulawesi Tengah, Indonesia',
      latitude: -0.9003,
      longitude: 119.8780,
    ),
    OfflineCity(
      name: 'Luwuk',
      country: 'Sulawesi Tengah, Indonesia',
      latitude: -0.9516,
      longitude: 122.7875,
    ),
    OfflineCity(
      name: 'Mamuju',
      country: 'Sulawesi Barat, Indonesia',
      latitude: -2.6748,
      longitude: 118.8885,
    ),
    OfflineCity(
      name: 'Makassar',
      country: 'Sulawesi Selatan, Indonesia',
      latitude: -5.1477,
      longitude: 119.4327,
    ),
    OfflineCity(
      name: 'Parepare',
      country: 'Sulawesi Selatan, Indonesia',
      latitude: -4.0135,
      longitude: 119.6255,
    ),
    OfflineCity(
      name: 'Palopo',
      country: 'Sulawesi Selatan, Indonesia',
      latitude: -3.0000,
      longitude: 120.2000,
    ),
    OfflineCity(
      name: 'Kendari',
      country: 'Sulawesi Tenggara, Indonesia',
      latitude: -3.9985,
      longitude: 122.5120,
    ),
    OfflineCity(
      name: 'Baubau',
      country: 'Sulawesi Tenggara, Indonesia',
      latitude: -5.4635,
      longitude: 122.6163,
    ),
    OfflineCity(
      name: 'Ambon',
      country: 'Maluku, Indonesia',
      latitude: -3.6554,
      longitude: 128.1908,
    ),
    OfflineCity(
      name: 'Tual',
      country: 'Maluku, Indonesia',
      latitude: -5.6409,
      longitude: 132.7475,
    ),
    OfflineCity(
      name: 'Sofifi',
      country: 'Maluku Utara, Indonesia',
      latitude: 0.7373,
      longitude: 127.5588,
    ),
    OfflineCity(
      name: 'Ternate',
      country: 'Maluku Utara, Indonesia',
      latitude: 0.7893,
      longitude: 127.3630,
    ),
    OfflineCity(
      name: 'Manokwari',
      country: 'Papua Barat, Indonesia',
      latitude: -0.8615,
      longitude: 134.0620,
    ),
    OfflineCity(
      name: 'Sorong',
      country: 'Papua Barat Daya, Indonesia',
      latitude: -0.8762,
      longitude: 131.2568,
    ),
    OfflineCity(
      name: 'Jayapura',
      country: 'Papua, Indonesia',
      latitude: -2.5916,
      longitude: 140.6690,
    ),
    OfflineCity(
      name: 'Nabire',
      country: 'Papua Tengah, Indonesia',
      latitude: -3.3667,
      longitude: 135.4833,
    ),
    OfflineCity(
      name: 'Wamena',
      country: 'Papua Pegunungan, Indonesia',
      latitude: -4.0950,
      longitude: 138.9400,
    ),
    OfflineCity(
      name: 'Merauke',
      country: 'Papua Selatan, Indonesia',
      latitude: -8.4932,
      longitude: 140.4018,
    ),
    OfflineCity(
      name: 'Mecca',
      country: 'Saudi Arabia',
      latitude: 21.3891,
      longitude: 39.8579,
    ),
    OfflineCity(
      name: 'Medina',
      country: 'Saudi Arabia',
      latitude: 24.5247,
      longitude: 39.5692,
    ),
    OfflineCity(
      name: 'London',
      country: 'United Kingdom',
      latitude: 51.5074,
      longitude: -0.1278,
    ),
    OfflineCity(
      name: 'New York',
      country: 'United States',
      latitude: 40.7128,
      longitude: -74.0060,
    ),
    OfflineCity(
      name: 'Singapore',
      country: 'Singapore',
      latitude: 1.3521,
      longitude: 103.8198,
    ),
    // Major cities worldwide, for choosing a location or labelling a GPS fix
    // without internet. Coordinates from OpenStreetMap (ODbL).
    OfflineCity(
      name: 'Istanbul',
      country: 'Turkey',
      latitude: 41.0064,
      longitude: 28.9759,
    ),
    OfflineCity(
      name: 'Ankara',
      country: 'Turkey',
      latitude: 39.9208,
      longitude: 32.854,
    ),
    OfflineCity(
      name: 'Cairo',
      country: 'Egypt',
      latitude: 30.0444,
      longitude: 31.2357,
    ),
    OfflineCity(
      name: 'Alexandria',
      country: 'Egypt',
      latitude: 31.1992,
      longitude: 29.8952,
    ),
    OfflineCity(
      name: 'Riyadh',
      country: 'Saudi Arabia',
      latitude: 24.6389,
      longitude: 46.716,
    ),
    OfflineCity(
      name: 'Jeddah',
      country: 'Saudi Arabia',
      latitude: 21.5504,
      longitude: 39.1742,
    ),
    OfflineCity(
      name: 'Dubai',
      country: 'United Arab Emirates',
      latitude: 25.0743,
      longitude: 55.1886,
    ),
    OfflineCity(
      name: 'Abu Dhabi',
      country: 'United Arab Emirates',
      latitude: 24.4538,
      longitude: 54.3774,
    ),
    OfflineCity(
      name: 'Doha',
      country: 'Qatar',
      latitude: 25.3109,
      longitude: 51.5082,
    ),
    OfflineCity(
      name: 'Kuwait City',
      country: 'Kuwait',
      latitude: 29.3797,
      longitude: 47.9734,
    ),
    OfflineCity(
      name: 'Manama',
      country: 'Bahrain',
      latitude: 26.2235,
      longitude: 50.5822,
    ),
    OfflineCity(
      name: 'Muscat',
      country: 'Oman',
      latitude: 23.6124,
      longitude: 58.5938,
    ),
    OfflineCity(
      name: 'Amman',
      country: 'Jordan',
      latitude: 31.9516,
      longitude: 35.924,
    ),
    OfflineCity(
      name: 'Baghdad',
      country: 'Iraq',
      latitude: 33.3062,
      longitude: 44.3872,
    ),
    OfflineCity(
      name: 'Tehran',
      country: 'Iran',
      latitude: 35.6893,
      longitude: 51.3896,
    ),
    OfflineCity(
      name: 'Damascus',
      country: 'Syria',
      latitude: 33.5131,
      longitude: 36.3096,
    ),
    OfflineCity(
      name: 'Beirut',
      country: 'Lebanon',
      latitude: 33.8892,
      longitude: 35.5026,
    ),
    OfflineCity(
      name: 'Casablanca',
      country: 'Morocco',
      latitude: 33.5945,
      longitude: -7.62,
    ),
    OfflineCity(
      name: 'Rabat',
      country: 'Morocco',
      latitude: 34.0218,
      longitude: -6.8409,
    ),
    OfflineCity(
      name: 'Algiers',
      country: 'Algeria',
      latitude: 36.7729,
      longitude: 3.0588,
    ),
    OfflineCity(
      name: 'Tunis',
      country: 'Tunisia',
      latitude: 36.8002,
      longitude: 10.1858,
    ),
    OfflineCity(
      name: 'Tripoli',
      country: 'Libya',
      latitude: 32.8967,
      longitude: 13.1778,
    ),
    OfflineCity(
      name: 'Khartoum',
      country: 'Sudan',
      latitude: 15.5636,
      longitude: 32.5349,
    ),
    OfflineCity(
      name: 'Lagos',
      country: 'Nigeria',
      latitude: 6.4551,
      longitude: 3.3942,
    ),
    OfflineCity(
      name: 'Kano',
      country: 'Nigeria',
      latitude: 11.994,
      longitude: 8.522,
    ),
    OfflineCity(
      name: 'Abuja',
      country: 'Nigeria',
      latitude: 9.0643,
      longitude: 7.4893,
    ),
    OfflineCity(
      name: 'Dakar',
      country: 'Senegal',
      latitude: 14.6934,
      longitude: -17.4479,
    ),
    OfflineCity(
      name: 'Nairobi',
      country: 'Kenya',
      latitude: -1.289,
      longitude: 36.8173,
    ),
    OfflineCity(
      name: 'Addis Ababa',
      country: 'Ethiopia',
      latitude: 9.0358,
      longitude: 38.7524,
    ),
    OfflineCity(
      name: 'Mogadishu',
      country: 'Somalia',
      latitude: 2.0349,
      longitude: 45.3419,
    ),
    OfflineCity(
      name: 'Dar es Salaam',
      country: 'Tanzania',
      latitude: -6.8161,
      longitude: 39.2804,
    ),
    OfflineCity(
      name: 'Karachi',
      country: 'Pakistan',
      latitude: 24.8547,
      longitude: 67.0207,
    ),
    OfflineCity(
      name: 'Lahore',
      country: 'Pakistan',
      latitude: 31.5657,
      longitude: 74.3142,
    ),
    OfflineCity(
      name: 'Islamabad',
      country: 'Pakistan',
      latitude: 33.6938,
      longitude: 73.0652,
    ),
    OfflineCity(
      name: 'Delhi',
      country: 'India',
      latitude: 28.6665,
      longitude: 77.217,
    ),
    OfflineCity(
      name: 'Mumbai',
      country: 'India',
      latitude: 19.055,
      longitude: 72.8692,
    ),
    OfflineCity(
      name: 'Hyderabad',
      country: 'India',
      latitude: 17.3606,
      longitude: 78.4741,
    ),
    OfflineCity(
      name: 'Dhaka',
      country: 'Bangladesh',
      latitude: 23.7644,
      longitude: 90.389,
    ),
    OfflineCity(
      name: 'Chittagong',
      country: 'Bangladesh',
      latitude: 22.3338,
      longitude: 91.8344,
    ),
    OfflineCity(
      name: 'Kabul',
      country: 'Afghanistan',
      latitude: 34.527,
      longitude: 69.1851,
    ),
    OfflineCity(
      name: 'Tashkent',
      country: 'Uzbekistan',
      latitude: 41.3123,
      longitude: 69.2787,
    ),
    OfflineCity(
      name: 'Kuala Lumpur',
      country: 'Malaysia',
      latitude: 3.1517,
      longitude: 101.6942,
    ),
    OfflineCity(
      name: 'George Town',
      country: 'Malaysia',
      latitude: 5.4142,
      longitude: 100.3287,
    ),
    OfflineCity(
      name: 'Bandar Seri Begawan',
      country: 'Brunei',
      latitude: 4.8895,
      longitude: 114.9418,
    ),
    OfflineCity(
      name: 'Colombo',
      country: 'Sri Lanka',
      latitude: 6.9389,
      longitude: 79.8542,
    ),
    OfflineCity(
      name: 'Male',
      country: 'Maldives',
      latitude: 4.178,
      longitude: 73.5107,
    ),
    OfflineCity(
      name: 'Bangkok',
      country: 'Thailand',
      latitude: 13.7525,
      longitude: 100.4935,
    ),
    OfflineCity(
      name: 'Manila',
      country: 'Philippines',
      latitude: 14.5904,
      longitude: 120.9804,
    ),
    OfflineCity(
      name: 'Tokyo',
      country: 'Japan',
      latitude: 35.6769,
      longitude: 139.7639,
    ),
    OfflineCity(
      name: 'Toronto',
      country: 'Canada',
      latitude: 43.6535,
      longitude: -79.3839,
    ),
    OfflineCity(
      name: 'Los Angeles',
      country: 'United States',
      latitude: 34.0537,
      longitude: -118.2428,
    ),
    OfflineCity(
      name: 'Chicago',
      country: 'United States',
      latitude: 41.8756,
      longitude: -87.6244,
    ),
    OfflineCity(
      name: 'Houston',
      country: 'United States',
      latitude: 29.7589,
      longitude: -95.3677,
    ),
    OfflineCity(
      name: 'Paris',
      country: 'France',
      latitude: 48.8589,
      longitude: 2.32,
    ),
    OfflineCity(
      name: 'Berlin',
      country: 'Germany',
      latitude: 52.5174,
      longitude: 13.3951,
    ),
    OfflineCity(
      name: 'Amsterdam',
      country: 'Netherlands',
      latitude: 52.3731,
      longitude: 4.8925,
    ),
    OfflineCity(
      name: 'Madrid',
      country: 'Spain',
      latitude: 40.4168,
      longitude: -3.7035,
    ),
    OfflineCity(
      name: 'Rome',
      country: 'Italy',
      latitude: 41.8933,
      longitude: 12.4829,
    ),
    OfflineCity(
      name: 'Stockholm',
      country: 'Sweden',
      latitude: 59.3251,
      longitude: 18.0711,
    ),
    OfflineCity(
      name: 'Sarajevo',
      country: 'Bosnia and Herzegovina',
      latitude: 43.8571,
      longitude: 18.4126,
    ),
    OfflineCity(
      name: 'Tirana',
      country: 'Albania',
      latitude: 41.3284,
      longitude: 19.818,
    ),
    OfflineCity(
      name: 'Johannesburg',
      country: 'South Africa',
      latitude: -26.205,
      longitude: 28.0497,
    ),
    OfflineCity(
      name: 'Cape Town',
      country: 'South Africa',
      latitude: -33.9288,
      longitude: 18.4172,
    ),
    OfflineCity(
      name: 'Auckland',
      country: 'New Zealand',
      latitude: -36.8521,
      longitude: 174.7632,
    ),
    OfflineCity(
      name: 'Baku',
      country: 'Azerbaijan',
      latitude: 40.3756,
      longitude: 49.8328,
    ),
    OfflineCity(
      name: 'Sydney',
      country: 'Australia',
      latitude: -33.8698,
      longitude: 151.2083,
    ),
    OfflineCity(
      name: 'Melbourne',
      country: 'Australia',
      latitude: -37.8142,
      longitude: 144.9632,
    ),
  ];

  static Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  static Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  /// Whether the phone's question for the location was ever shown. Android
  /// shows it no more after a second refusal, so it must not come by itself
  /// again.
  static bool get permissionAsked =>
      HiveService.getSetting(HiveConstants.locationPermissionAskedKey) == true;

  static Future<LocationPermission> requestPermission() async {
    await HiveService.noteSetting(
      HiveConstants.locationPermissionAskedKey,
      true,
    );
    return await Geolocator.requestPermission();
  }

  static bool isAllowed(LocationPermission permission) =>
      permission == LocationPermission.always ||
      permission == LocationPermission.whileInUse;

  /// Asks for the permission when it is missing. Kept apart from
  /// [getCurrentPosition], so that the time someone takes to answer does not
  /// count as a slow GPS.
  static Future<bool> ensureAccess() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await requestPermission();
      }
      return isAllowed(permission);
    } catch (_) {
      return false;
    }
  }

  /// The position of the phone, or null without access. Never asks for it.
  static Future<Position?> getCurrentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      if (!isAllowed(await Geolocator.checkPermission())) return null;

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// The last position that any app on the phone asked for, or null without
  /// access. Starts no measurement and never asks for the permission.
  static Future<Position?> getLastKnownPosition() async {
    try {
      if (!isAllowed(await Geolocator.checkPermission())) return null;
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  /// Whether the user allows only a position that is kilometres off.
  static Future<bool> isApproximateOnly() async {
    try {
      return await Geolocator.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced;
    } catch (_) {
      return false;
    }
  }

  /// City and "Province, Country" of a coordinate from the phone's geocoder,
  /// or null when it has no answer (no internet, no geocoder on the phone).
  static Future<({String city, String country})?> geocode(
    double latitude,
    double longitude, {
    @visibleForTesting
    Future<List<Placemark>> Function(double latitude, double longitude) lookUp =
        placemarkFromCoordinates,
  }) async {
    try {
      final placemarks = await lookUp(
        approximateDegrees(latitude),
        approximateDegrees(longitude),
      ).timeout(const Duration(seconds: 10));
      if (placemarks.isEmpty) return null;
      final placemark = placemarks.first;
      final city = _firstNonEmpty([
        placemark.locality,
        placemark.subAdministrativeArea,
        placemark.administrativeArea,
      ]);
      final country = _firstNonEmpty([placemark.country]);
      if (city == null || country == null) return null;
      final province = placemark.administrativeArea;
      // Same "Province, Country" shape as the built-in cities, so the
      // province can be used to pick the right Indonesian timezone.
      return (
        city: city,
        country: province != null && province.isNotEmpty && province != city
            ? '$province, $country'
            : country,
      );
    } catch (_) {
      return null;
    }
  }

  static String? _firstNonEmpty(List<String?> values) {
    for (final value in values) {
      if (value != null && value.trim().isNotEmpty) return value;
    }
    return null;
  }

  /// How far a built-in city may be from a place that carries its name.
  static const double _nearbyCityMeters = 50000;

  /// Whether a saved place carries the name of a built-in city it is not
  /// near. Versions up to 1.0.0+3 named any GPS place after the closest
  /// built-in city, however far, when the geocoder had no answer.
  static bool isNamedAfterDistantCity(
    double latitude,
    double longitude, {
    required String city,
    required String country,
  }) => defaultCities.any(
    (c) =>
        c.name == city &&
        c.country == country &&
        _metersTo(c, latitude, longitude) > _nearbyCityMeters,
  );

  static double _metersTo(
    OfflineCity city,
    double latitude,
    double longitude,
  ) => Geolocator.distanceBetween(
    latitude,
    longitude,
    city.latitude,
    city.longitude,
  );
}
