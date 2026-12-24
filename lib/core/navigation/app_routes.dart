class AppRoutes {
  const AppRoutes._();

  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const schedule = '/schedule';
  static const monthSchedule = '/schedule/month';
  static const quran = '/quran';
  static const islamicContent = '/islamic-content';
  static const asmaulHusna = '/islamic-content/asmaul-husna';
  static const duas = '/islamic-content/duas';
  static const hijriCalendar = '/islamic-content/hijri-calendar';
  static const islamicTips = '/islamic-content/tips';
  static const dhikr = '/islamic-content/dhikr';

  /// Tabs of [dhikr]: the dhikr after the prayer and the free counter.
  static const dhikrAfterPrayer = '/islamic-content/dhikr?tab=after-prayer';
  static const dhikrTally = '/islamic-content/dhikr?tab=counter';
  static const prayerGuide = '/islamic-content/prayer-guide';
  static const qibla = '/qibla';
  static const mosque = '/mosque';
  static const tracker = '/tracker';
  static const settings = '/settings';
  static const notificationHealth = '/settings/notification-health';
  static const privacy = '/settings/privacy';
  static const adhanRecordings = '/settings/adhan-recordings';
  static const more = '/more';

  /// The [tracker] on [day], a key as dayKey writes it: "2026-12-24".
  static String trackerOn(String day) => '$tracker?day=$day';

  static String quranSurah(int surahId, {int? scrollTo}) {
    final base = '$quran/surah/$surahId';
    if (scrollTo == null) return base;
    return '$base?scroll_to=$scrollTo';
  }
}
