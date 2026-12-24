class LocationEntity {
  const LocationEntity({
    required this.latitude,
    required this.longitude,
    required this.city,
    required this.country,
    this.timezoneName,
    this.isAssumed = false,
    this.isLoading = false,
    this.errorMessage,
  });

  final double latitude;
  final double longitude;
  final String city;
  final String country;

  /// The timezone of a town chosen by hand, or the one the phone used when
  /// GPS found this place, kept only where the country alone does not settle
  /// it. Null means: work it out from [country] and the coordinates.
  final String? timezoneName;

  /// Whether this only stands in for a place that nobody has chosen yet.
  final bool isAssumed;
  final bool isLoading;
  final String? errorMessage;

  /// Name to show for this place. A GPS place that no geocoder could name
  /// has coordinates as its [city] and no [country].
  String get label =>
      [city.trim(), country.trim()].where((part) => part.isNotEmpty).join(', ');

  LocationEntity copyWith({
    double? latitude,
    double? longitude,
    String? city,
    String? country,
    String? timezoneName,
    bool? isLoading,
    String? errorMessage,
  }) {
    return LocationEntity(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      city: city ?? this.city,
      country: country ?? this.country,
      timezoneName: timezoneName ?? this.timezoneName,
      isAssumed: isAssumed,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}
