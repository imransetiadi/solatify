class HiveConstants {
  static const String settingsBox = 'settings';
  static const String trackerBox = 'prayer_tracker';
  static const String locationBox = 'location_cache';
  static const String quranDetailBox = 'quran_surah_details';
  static const String quranBookmarksBox = 'quran_bookmarks';
  static const String mosqueCacheBox = 'mosque_cache';

  /// When the adhans were last planned, or why that failed.
  static const String notificationHistoryKey = 'notification_history';

  /// Whether the phone's question for the location was ever shown.
  static const String locationPermissionAskedKey = 'location_permission_asked';

  /// What the settings box holds about this phone and not about its user. It
  /// would be wrong on another phone, so it stays out of the backup.
  static const Set<String> phoneKeys = {
    notificationHistoryKey,
    locationPermissionAskedKey,
  };
}
