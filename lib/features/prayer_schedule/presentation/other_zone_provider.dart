import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';

/// Asks the phone for its time zone. A provider so tests can answer.
final phoneZoneCheckProvider = Provider<Future<String?> Function()>(
  (ref) => () async {
    await PrayerTimezoneService.loadDeviceTimezone();
    return PrayerTimezoneService.deviceTimezone;
  },
);

/// The time zone of the phone: at first as found when the app started, or asked
/// for when a slow phone had not answered by then. Asked again when the app
/// comes back: after a flight it has changed in the meantime.
class PhoneZoneNotifier extends StateNotifier<String?>
    with WidgetsBindingObserver {
  PhoneZoneNotifier(this._check) : super(PrayerTimezoneService.deviceTimezone) {
    WidgetsBinding.instance.addObserver(this);
    if (state == null) _refresh();
  }

  final Future<String?> Function() _check;

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final zone = await _check();
    if (mounted) state = zone;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final phoneZoneProvider = StateNotifierProvider<PhoneZoneNotifier, String?>(
  (ref) => PhoneZoneNotifier(ref.watch(phoneZoneCheckProvider)),
);

/// True while the clock of the phone is not that of the place with the prayer
/// times, until the user says that this is meant. Asked again on the next
/// journey.
class OtherZoneNotifier extends StateNotifier<bool> {
  OtherZoneNotifier(this._phoneZone, {required bool isOther})
    : super(isOther && HiveService.getSetting(_keptKey) != _phoneZone) {
    if (!isOther &&
        _phoneZone != null &&
        HiveService.getSetting(_keptKey) != null) {
      HiveService.noteSetting(_keptKey, null);
    }
  }

  /// The zone of the phone in which the user wanted to keep the place.
  static const _keptKey = 'place_kept_in_zone';

  final String? _phoneZone;

  Future<void> keepPlace() async {
    state = false;
    await HiveService.noteSetting(_keptKey, _phoneZone);
  }
}

final otherZoneProvider =
    StateNotifierProvider.autoDispose<OtherZoneNotifier, bool>((ref) {
      final phoneZone = ref.watch(phoneZoneProvider);
      final place = ref.watch(locationProvider);
      return OtherZoneNotifier(
        // While a new place is being looked up there is nothing to compare.
        place.isLoading ? null : phoneZone,
        isOther:
            !place.isLoading &&
            phoneZone != null &&
            PrayerTimezoneService.differNow(
              phoneZone,
              PrayerTimezoneService.forLocation(place),
            ),
      );
    });
