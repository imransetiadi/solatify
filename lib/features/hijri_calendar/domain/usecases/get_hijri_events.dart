import '../entities/hijri_event.dart';
import '../repositories/hijri_calendar_repository.dart';

class GetHijriEvents {
  const GetHijriEvents(this.repository);

  final HijriCalendarRepository repository;

  Future<List<HijriEvent>> execute({
    required DateTime today,
    int dayAdjustment = 0,
  }) async {
    return repository.getHijriEvents(
      today: today,
      dayAdjustment: dayAdjustment,
    );
  }
}
