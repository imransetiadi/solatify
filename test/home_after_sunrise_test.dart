import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';

void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 22, hour, minute);
  final today = {
    'subuh': at(4, 14),
    'dzuhur': at(11, 55),
    'ashar': at(15, 21),
    'magrib': at(18, 9),
    'isya': at(19, 25),
  };
  final tomorrow = {
    'subuh': DateTime(2026, 12, 23, 4, 14),
    'dzuhur': DateTime(2026, 12, 23, 11, 56),
  };
  final sunrise = at(5, 34);

  ({String active, String next}) slotAt(DateTime now, {DateTime? rise}) {
    final slot = resolvePrayerSlot(
      now: now,
      today: today,
      tomorrow: tomorrow,
      sunrise: rise,
    )!;
    return (active: slot.active, next: slot.next);
  }

  test('Fajr stops being the current prayer at sunrise', () {
    expect(slotAt(at(4, 14), rise: sunrise), (active: 'Subuh', next: 'Dzuhur'));
    expect(slotAt(at(5, 33), rise: sunrise), (active: 'Subuh', next: 'Dzuhur'));
    expect(slotAt(at(5, 34), rise: sunrise), (active: '', next: 'Dzuhur'));
    expect(slotAt(at(10), rise: sunrise), (active: '', next: 'Dzuhur'));
    expect(slotAt(at(11, 55), rise: sunrise), (
      active: 'Dzuhur',
      next: 'Ashar',
    ));
  });

  test('the rest of the day is unchanged', () {
    expect(slotAt(at(2), rise: sunrise), (active: 'Isya', next: 'Subuh'));
    expect(slotAt(at(16), rise: sunrise), (active: 'Ashar', next: 'Magrib'));
    expect(slotAt(at(18, 30), rise: sunrise), (active: 'Magrib', next: 'Isya'));
    expect(slotAt(at(23), rise: sunrise), (active: 'Isya', next: 'Subuh'));
  });

  test('without a usable sunrise Fajr runs until Dhuhr as before', () {
    expect(slotAt(at(10)), (active: 'Subuh', next: 'Dzuhur'));
  });
}
