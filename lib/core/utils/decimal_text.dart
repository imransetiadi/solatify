import 'package:intl/intl.dart';

/// [value] with one decimal place: "1,2" in Indonesian, "1.2" in English.
///
/// Not for coordinates, which are written with a point everywhere.
String oneDecimal(num value, {required bool isEnglish}) =>
    NumberFormat('0.0', isEnglish ? 'en' : 'id').format(value);
