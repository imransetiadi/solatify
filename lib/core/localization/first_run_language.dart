import 'dart:ui' show Locale;

/// Indonesian (`in` is its old code), Malay, and the regional languages of
/// Indonesia that phones offer.
const _indonesianReaders = {
  'id', 'in', 'ms', 'jv', 'jw', 'su', 'min', 'ace', 'ban', 'bug', 'mad', //
};

/// The app language to start with before the user has chosen one: Indonesian
/// for a [phone] set to a language or region of Indonesia, else English.
String firstRunLanguage(Locale phone) =>
    _indonesianReaders.contains(phone.languageCode) || phone.countryCode == 'ID'
    ? 'id'
    : 'en';
