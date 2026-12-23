import 'package:adhan/adhan.dart' show HighLatitudeRule;

/// The Isha of a day and the Fajr after it.
typedef IshaAndFajr = ({DateTime isha, DateTime fajr});

/// Rounding and the minutes a method adds can part two times that fall
/// together.
const Duration _together = Duration(minutes: 15);

/// True where the twilight lasts all night and the high-latitude rule puts
/// both prayers at the same moment, in the middle of the night.
bool beginTogether(IshaAndFajr night) =>
    night.fajr.difference(night.isha) < _together;

/// Whether Isha is the prayer after Maghrib. When both begin together, rounding
/// can put it one to three minutes after Fajr, and it still is. In the far
/// north a method can also put it well after Fajr, which then comes first.
bool ishaComesNext(IshaAndFajr night) =>
    night.isha.difference(night.fajr) <= const Duration(minutes: 5);

/// The rule that the documentation of the adhan library recommends at
/// [latitude], or null where it has none to recommend: one-seventh of the
/// night "for locations above 48° latitude to prevent prayer times that would
/// be difficult to perform" (METHODS.md of adhan-js).
HighLatitudeRule? recommendedHighLatitudeRule(double latitude) =>
    latitude.abs() > 48 ? HighLatitudeRule.seventh_of_the_night : null;
