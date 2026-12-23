import 'package:intl/intl.dart';

/// About how large the recitation of each surah is, in tenths of a megabyte:
/// Mishary Alafasy at 128 kbit/s. Read on 2026-12-23 from the files of whole
/// surahs on cdn.islamic.network, less the 0.7 MB these have more than the
/// files of the verses. For the eleven surahs that were counted verse by verse
/// this is at most 8 % or 0.1 MB off.
// dart format off
const _tenthsOfMegabyte = [
  8, 1211, 755, 766, 604, 695, 798, 293, 579, 433,
  444, 403, 196, 195, 151, 406, 318, 320, 204, 259,
  252, 282, 239, 293, 175, 294, 250, 303, 204, 186,
  113, 83, 280, 181, 168, 168, 233, 170, 259, 252,
  184, 186, 195, 93, 103, 152, 117, 114, 81, 88,
  86, 76, 72, 76, 107, 113, 130, 97, 99, 71,
  45, 33, 40, 51, 56, 58, 72, 72, 64, 50,
  44, 52, 38, 51, 32, 49, 46, 45, 40, 34,
  24, 20, 48, 24, 30, 15, 16, 20, 33, 18,
  12, 16, 9, 5, 9, 14, 6, 19, 8, 10,
  9, 9, 3, 8, 6, 5, 8, 3, 7, 4,
  5, 2, 4, 7,
];
// dart format on

int recitationBytes(int surah) => _tenthsOfMegabyte[surah - 1] * 100000;

/// "7,9 MB", "122 MB" or "1,4 GB", with the decimal sign of [language].
String megabytes(int bytes, String language) {
  final number = NumberFormat.decimalPattern(language);
  if (bytes >= 1000 * 1000 * 1000) {
    number.maximumFractionDigits = 1;
    return '${number.format(bytes / 1e9)} GB';
  }
  number.maximumFractionDigits = bytes < 10 * 1000 * 1000 ? 1 : 0;
  return '${number.format(bytes / 1e6)} MB';
}
