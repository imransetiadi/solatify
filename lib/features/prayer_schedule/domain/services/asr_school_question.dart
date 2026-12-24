import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';

/// Whether to ask in [country] when Asr begins, because it has many mosques of
/// both schools: Pakistan, India, Bangladesh and Afghanistan, the countries
/// where the method of Karachi is suggested. Most Muslims there are Hanafi, but
/// those of Kerala, for example, are Shafi'i.
bool asksWhenAsrBegins(String country) =>
    suggestCalculationMethod(country) == 'Karachi';
