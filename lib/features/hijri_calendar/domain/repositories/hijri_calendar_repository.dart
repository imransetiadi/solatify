import '../entities/hijri_correction.dart';
import '../entities/hijri_event.dart';

abstract class HijriCalendarRepository {
  /// The events of the Hijri year of [today] and of the next one.
  Future<List<HijriEvent>> getHijriEvents({
    required DateTime today,
    HijriCorrection hijri = const HijriCorrection(),
  });
}
