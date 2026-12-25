import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_city_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

final bundledTownsProvider = Provider<BundledTowns>((ref) => BundledTowns());

/// Which names the saved places have: the language, and the edition of the
/// list they are from. Raise the edition when names in the list change.
const _key = 'place_names';
const _edition = 2;

/// Keeps the names of the saved places in the language of the app. They are
/// saved as words, in the language of the day the place was chosen.
final placeNamesProvider = Provider<void>((ref) {
  final language = ref.watch(settingsProvider.select((s) => s.language));
  var current = true;
  ref.onDispose(() => current = false);

  Future<void> follow() async {
    final wanted = '$language $_edition';
    if (HiveService.getSetting(_key) == wanted) return;
    await ref.read(locationProvider.notifier).savedPlaceRead;
    if (!current) return;
    final own = ref.read(locationProvider);
    final other = ref.read(otherCityProvider);
    final places = [if (!own.isAssumed) own, ?other];
    if (places.isEmpty) return;
    final names = await ref.read(bundledTownsProvider).inLanguage([
      for (final place in places)
        (
          city: place.city,
          country: place.country,
          latitude: place.latitude,
          longitude: place.longitude,
        ),
    ], isEnglish: language == 'en');
    for (final (index, place) in places.indexed) {
      final name = names[index];
      if (!current) return;
      if (name == null ||
          (name.city == place.city && name.country == place.country)) {
        continue;
      }
      final isDone = identical(place, other)
          ? identical(ref.read(otherCityProvider), other) &&
                await ref
                    .read(otherCityProvider.notifier)
                    .show(
                      place.copyWith(city: name.city, country: name.country),
                    )
          : await ref
                .read(locationProvider.notifier)
                .rename(place, city: name.city, country: name.country);
      // Again at the next start.
      if (!isDone) return;
    }
    if (current) await HiveService.saveSetting(_key, wanted);
  }

  // Without it the old names stay until the next start.
  follow().catchError(
    (Object e) => debugPrint('Names of places not changed: $e'),
  );
});
