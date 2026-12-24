# Copy of adhan 2.0.0+1

From https://pub.dev/packages/adhan (MIT, see `LICENSE`), without its tests and
example. The package had its last release in 2023.

Two functions are changed.

`Astronomical.correctedHourAngle` in `lib/src/internal/astronomical.dart`
corrected the time at which the sun reaches an angle with a single step. When
the sun only just reaches the angle, that step runs away. Between latitude 48
and 66 this gave a wrong Isha on about two days a year, such as 00:21 instead of
00:49 in Birmingham on 21 July 2026, and 16:11 in Orkanger on 28 August 2025.
Now, when the step is larger than a minute, the time is searched for between
solar noon and solar midnight. On all other days the result is the same as
before.

`test/twilight_edges_test.dart` compares it with PyEphem. When you update to
another version, keep this change or check that the test passes without it.

`CalculationParameters.nightPortions` threw for the rule `twilight_angle` when a
method has no angle for Isha, as Umm al-Qura and Qatar (90 minutes after
Maghrib), and there were no prayer times at all. Now Fajr follows its own angle
and Isha keeps its minutes, as in adhan-js. `test/every_method_and_rule_test.dart`
tries every method with every rule.
