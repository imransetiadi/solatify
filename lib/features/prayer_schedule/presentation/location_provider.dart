import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/utils/full_storage.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/data/datasources/location_local_data_source.dart';
import 'package:solatify/features/prayer_schedule/data/repositories/location_repository_impl.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

final locationLocalDataSourceProvider = Provider<LocationLocalDataSource>((
  ref,
) {
  return const LocationLocalDataSourceImpl();
});

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  final localDataSource = ref.watch(locationLocalDataSourceProvider);
  return LocationRepositoryImpl(
    localDataSource: localDataSource,
    nearestTowns: (latitude, longitude) =>
        BundledTowns().nearest(latitude, longitude),
    isEnglish: () => ref.read(settingsProvider).language == 'en',
  );
});

final updateLocationUseCaseProvider = Provider<UpdateLocation>((ref) {
  final repository = ref.watch(locationRepositoryProvider);
  return UpdateLocation(repository);
});

class LocationNotifier extends StateNotifier<LocationEntity> {
  LocationNotifier(this._repository, this._updateLocation)
    : super(
        const LocationEntity(
          latitude: -6.2088,
          longitude: 106.8456,
          city: 'Jakarta',
          country: 'Indonesia',
          isAssumed: true,
          isLoading: true,
        ),
      ) {
    _init();
  }

  final LocationRepository _repository;
  final UpdateLocation _updateLocation;

  /// Done when [state] is the place that the user chose or found last time.
  late final Future<LocationEntity> savedPlaceRead = _readSavedPlace();

  Future<LocationEntity> _readSavedPlace() async =>
      state = await _repository.getCachedLocation();

  Future<void> _init() async {
    final cached = await savedPlaceRead;
    // A place found while offline gets its name once there is internet.
    final named = await _repository.completeName(cached);
    if (named != null && mounted && identical(state, cached)) state = named;
  }

  int _latestChange = 0;

  Future<bool> updateLocationWithGPS() async {
    final change = ++_latestChange;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      // GPS can take many seconds. A city chosen in the meantime stays.
      final newLocation = await _updateLocation.executeWithGPS(
        stillWanted: () => change == _latestChange,
      );
      if (newLocation == null) return true;
      state = newLocation.copyWith(isLoading: false);
      return true;
    } catch (e) {
      if (change != _latestChange) return false;
      if (isStorageFull(e)) HiveService.reportSaveFailure(e);
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  /// Gives [place] other words and returns whether it was done. A place chosen
  /// in the meantime stays.
  Future<bool> rename(
    LocationEntity place, {
    required String city,
    required String country,
  }) async {
    if (!identical(state, place)) return false;
    final renamed = place.copyWith(city: city, country: country);
    await _repository.cacheLocation(renamed);
    if (!mounted || !identical(state, place)) return false;
    state = renamed;
    return true;
  }

  /// Returns whether [city] is the place from now on.
  Future<bool> setManualCity(OfflineCity city) async {
    _latestChange++;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final newLocation = await _updateLocation.executeWithManual(
        city.latitude,
        city.longitude,
        city.name,
        city.country,
        timezoneName: city.timezoneName,
      );
      state = newLocation.copyWith(isLoading: false);
      return true;
    } catch (e) {
      debugPrint('Saving the chosen city failed: $e');
      state = state.copyWith(isLoading: false);
      HiveService.reportSaveFailure(e);
      return false;
    }
  }
}

final locationProvider =
    StateNotifierProvider<LocationNotifier, LocationEntity>((ref) {
      final repository = ref.watch(locationRepositoryProvider);
      final updateLocation = ref.watch(updateLocationUseCaseProvider);
      return LocationNotifier(repository, updateLocation);
    });
