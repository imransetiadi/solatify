import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = [Locale('id'), Locale('en')];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('id'));
  }

  bool get isEnglish => locale.languageCode == 'en';

  String get navHome => isEnglish ? 'Home' : 'Beranda';
  String get navSchedule => isEnglish ? 'Schedule' : 'Jadwal';
  String get navQuran => isEnglish ? 'Qur\'an' : 'Qur\'an';
  String get navContent => isEnglish ? 'Content' : 'Konten';
  String get navQibla => isEnglish ? 'Qibla' : 'Kiblat';
  String get navMosque => isEnglish ? 'Mosques' : 'Masjid';
  String get navSettings => isEnglish ? 'Settings' : 'Pengaturan';
  String get navMore => isEnglish ? 'More' : 'Lainnya';
  String get navTracker => isEnglish ? 'Worship Tracker' : 'Tracker Ibadah';
  String get navQiblaHint =>
      isEnglish ? 'Find the Kaaba direction' : 'Temukan arah Ka\'bah';
  String get navMosqueHint =>
      isEnglish ? 'Mosques around you' : 'Masjid di sekitar kamu';
  String get navTrackerHint =>
      isEnglish ? 'Log daily prayers & streaks' : 'Catat salat harian & streak';
  String get navSettingsHint =>
      isEnglish ? 'Method, notifications, theme' : 'Metode, notifikasi, tema';

  String get calculationMethod =>
      isEnglish ? 'Calculation Method' : 'Metode Perhitungan';
  String get asrMadhab => isEnglish ? 'Asr Calculation' : 'Perhitungan Ashar';
  String get asrMadhabStandard => isEnglish
      ? 'Standard (Shafi\'i, Maliki, Hanbali)'
      : 'Standar (Syafi\'i, Maliki, Hanbali)';
  String get asrMadhabHanafi => 'Hanafi';
  String asrMadhabLabel(String key) =>
      key == 'hanafi' ? asrMadhabHanafi : asrMadhabStandard;
  String get asrQuestionTitle => isEnglish
      ? 'When does Asr begin at your mosque?'
      : 'Kapan Ashar dimulai di masjidmu?';
  String get asrQuestionNote => isEnglish
      ? 'The Hanafi school begins Asr later than the other schools. Your '
            'answer holds for every city, and you can change it in Settings.'
      : 'Mazhab Hanafi memulai Ashar lebih akhir daripada mazhab lain. '
            'Pilihanmu berlaku di semua kota dan bisa diubah di Pengaturan.';
  String get highLatitudeRule =>
      isEnglish ? 'High-Latitude Rule' : 'Aturan Lintang Tinggi';
  String highLatitudeRuleLabel(String key) => switch (key) {
    'seventh' => isEnglish ? 'One-seventh of the night' : 'Sepertujuh malam',
    'twilight' => isEnglish ? 'Twilight angle' : 'Sudut senja',
    'diyanet' => isEnglish ? "Diyanet's own rule" : 'Aturan Diyanet sendiri',
    _ => isEnglish ? 'Middle of the night' : 'Tengah malam',
  };
  String highLatitudeRuleDescription(String key) => switch (key) {
    'seventh' =>
      isEnglish
          ? 'Fajr is never earlier than the last seventh of the night, and '
                'Isha never later than the first seventh.'
          : 'Subuh tidak lebih awal dari sepertujuh malam terakhir, dan Isya '
                'tidak lebih lambat dari sepertujuh malam pertama.',
    'twilight' =>
      isEnglish
          ? 'Like one-seventh, but the fraction of the night is the twilight '
                'angle divided by 60.'
          : 'Seperti sepertujuh, tetapi bagian malamnya adalah sudut senja '
                'dibagi 60.',
    _ =>
      isEnglish
          ? 'Fajr is never earlier, and Isha never later, than the middle of '
                'the night.'
          : 'Subuh tidak lebih awal, dan Isya tidak lebih lambat, dari '
                'tengah malam.',
  };
  String get diyanetRuleNote => isEnglish
      ? 'You use the method of Diyanet, which has a rule of its own for the '
            'short nights in the north. The times follow that rule here, so '
            'there is nothing to pick.'
      : 'Kamu memakai metode Diyanet, yang punya aturan sendiri untuk malam '
            'pendek di utara. Waktu salat di sini mengikuti aturan itu, jadi '
            'tidak ada yang perlu dipilih.';
  String get diyanetRuleDescription => isEnglish
      ? 'Where twilight lasts all night, Isha is a share of the night after '
            'Maghrib and Fajr a share before sunrise. The weeks before and '
            'after lead up to it evenly.'
      : 'Saat senja berlangsung sepanjang malam, Isya masuk pada sebagian '
            'malam setelah Magrib dan Subuh pada sebagian malam sebelum '
            'matahari terbit. Pada minggu-minggu sebelum dan sesudahnya '
            'waktunya bergeser sedikit demi sedikit.';
  String get highLatitudeRuleNote => isEnglish
      ? 'Only matters in far-north or far-south places, in seasons when '
            'twilight lasts all night. Ask your local mosque which rule it '
            'follows.'
      : 'Hanya berpengaruh di wilayah sangat utara atau selatan, saat senja '
            'berlangsung sepanjang malam. Tanyakan ke masjid setempat aturan '
            'mana yang diikuti.';
  String get ishaFajrTogetherTitle => isEnglish
      ? 'Isha and Fajr begin together'
      : 'Isya dan Subuh masuk bersamaan';
  String get ishaFajrTogetherNote => isEnglish
      ? 'Twilight lasts all night here in this season, so a rule sets these '
            'two times. Pick the one that comes closest to your local mosque.'
      : 'Di musim ini senja di sini berlangsung sepanjang malam, jadi kedua '
            'waktu itu ditentukan dengan aturan. Pilih yang paling dekat '
            'dengan jadwal masjid setempat.';
  String ruleInUse(String rule) =>
      isEnglish ? '$rule (in use)' : '$rule (dipakai sekarang)';
  String get highLatitudeRuleRecommended => isEnglish
      ? 'Recommended above 48° latitude by Adhan, the library that works '
            'out the times'
      : 'Disarankan untuk lintang di atas 48° oleh Adhan, pustaka penghitung '
            'waktunya';
  String get hijriMonths => isEnglish ? 'Hijri Calendar' : 'Kalender Hijriah';

  /// [days] is the adjustment that choosing another calendar takes away.
  String hijriMonthsNote(int days) => [
    isEnglish
        ? 'A Hijri month can begin on another day from country to country. '
              'Pick the calendar in use where you live. Dates in years whose '
              'calendar has not been published yet are an estimate and can '
              'still move by a day. If your community follows another '
              'calendar, use $hijriAdjustment.'
        : 'Awal bulan Hijriah bisa berbeda antarnegara. Pilih kalender yang '
              'dipakai di tempatmu. Tanggal di tahun yang kalendernya belum '
              'terbit masih perkiraan dan bisa bergeser sehari. Bila '
              'komunitasmu memakai kalender lain, pakai $hijriAdjustment.',
    if (days != 0)
      isEnglish
          ? 'Your adjustment of ${hijriAdjustmentLabel(days)} is removed when '
                'you pick another calendar.'
          : 'Penyesuaian ${hijriAdjustmentLabel(days)} yang sekarang dipakai '
                'akan dihapus bila kamu memilih kalender lain.',
  ].join(' ');
  String hijriMonthsLabel(HijriMonths months) => switch (months) {
    HijriMonths.ummAlQura => 'Umm al-Qura',
    HijriMonths.indonesia => 'Indonesia (Kemenag)',
    HijriMonths.malaysiaSingapore =>
      isEnglish ? 'Malaysia and Singapore' : 'Malaysia dan Singapura',
  };
  String hijriMonthsDescription(HijriMonths months) => switch (months) {
    HijriMonths.ummAlQura =>
      isEnglish
          ? 'The official calendar of Saudi Arabia.'
          : 'Kalender resmi Arab Saudi.',
    HijriMonths.indonesia =>
      isEnglish
          ? 'The calendar of the Ministry of Religious Affairs (Kemenag). The '
                'government still announces Ramadan, Shawwal and Dhu al-Hijjah '
                'the evening before.'
          : 'Kalender Kementerian Agama. Awal Ramadan, Syawal, dan Dzulhijjah '
                'tetap ditetapkan pemerintah lewat sidang isbat.',
    HijriMonths.malaysiaSingapore =>
      isEnglish
          ? 'The calendar of JAKIM and MUIS. The beginning of Ramadan and the '
                'Eids is still announced officially.'
          : 'Kalender JAKIM dan MUIS. Awal Ramadan dan hari raya tetap '
                'menunggu pengumuman resmi.',
  };

  String get hijriQuestionTitle => isEnglish
      ? 'Which Hijri calendar do you follow?'
      : 'Kalender Hijriah mana yang kamu ikuti?';
  String get hijriQuestionNote => isEnglish
      ? 'Their dates differ, and either can still move by a day with the '
            'official announcement. You can change this in Settings at any '
            'time.'
      : 'Tanggalnya berbeda di kedua kalender ini, dan masih bisa bergeser '
            'sehari mengikuti penetapan resmi. Bisa diubah kapan saja di '
            'Pengaturan.';
  String hijriCalendarInUse(HijriMonths months) =>
      '${hijriMonthsLabel(months)} '
      '(${isEnglish ? 'in use now' : 'dipakai sekarang'})';

  /// The date of a day of worship in Saudi Arabia, under another one.
  String dateInSaudiArabia(String date) => isEnglish
      ? 'In Saudi Arabia: $date (Umm al-Qura)'
      : 'Di Arab Saudi: $date (Umm al-Qura)';

  /// The calendar within a sentence.
  String _hijriMonthsName(HijriMonths months) => switch (months) {
    HijriMonths.ummAlQura =>
      isEnglish ? 'the Umm al-Qura calendar' : 'kalender Umm al-Qura',
    HijriMonths.indonesia =>
      isEnglish
          ? 'the calendar of Indonesia\'s Ministry of Religious Affairs'
          : 'kalender Kementerian Agama Indonesia',
    HijriMonths.malaysiaSingapore =>
      isEnglish
          ? 'the calendar of Malaysia and Singapore'
          : 'kalender Malaysia dan Singapura',
  };
  String get hijriAdjustment =>
      isEnglish ? 'Hijri Date Adjustment' : 'Penyesuaian Tanggal Hijriah';
  String hijriAdjustmentLabel(int days) => switch (days) {
    0 => isEnglish ? 'No adjustment' : 'Tanpa penyesuaian',
    _ =>
      isEnglish
          ? '${days > 0 ? '+' : ''}$days ${days.abs() == 1 ? 'day' : 'days'}'
          : '${days > 0 ? '+' : ''}$days hari',
  };
  String hijriAdjustmentNote(HijriMonths months) => isEnglish
      ? 'Event dates follow ${_hijriMonthsName(months)}. Local moon sighting or '
            'your country\'s announcement can differ by a day or two; shift the '
            'dates here to match.'
      : 'Tanggal acara mengikuti ${_hijriMonthsName(months)}. Rukyat setempat atau '
            'pengumuman pemerintah negaramu bisa berbeda satu atau dua hari; '
            'geser tanggal di sini agar sesuai.';

  /// [days] is the adjustment that the user has chosen.
  String hijriCalendarNote(int days, HijriMonths months) {
    final calendar = _hijriMonthsName(months);
    if (days != 0) {
      return isEnglish
          ? 'Dates follow $calendar, moved by '
                '${hijriAdjustmentLabel(days)} as chosen in Settings, '
                '$hijriAdjustment.'
          : 'Tanggal mengikuti $calendar, digeser '
                '${hijriAdjustmentLabel(days)} sesuai pilihanmu di '
                'Pengaturan, $hijriAdjustment.';
    }
    return isEnglish
        ? 'Dates follow $calendar and may differ by a day from '
              'the official announcement. Change them in Settings, '
              '$hijriAdjustment.'
        : 'Tanggal mengikuti $calendar dan bisa berbeda 1 hari '
              'dari penetapan resmi pemerintah. Ubah di Pengaturan, '
              '$hijriAdjustment.';
  }

  String prayerCorrectionTitle(String prayerName) =>
      isEnglish ? '$prayerName correction' : 'Koreksi $prayerName';
  String get language => isEnglish ? 'Language' : 'Bahasa';
  String get chooseLanguage => isEnglish ? 'Choose Language' : 'Pilih Bahasa';
  String get theme => isEnglish ? 'Theme' : 'Tema';
  String get appTheme => isEnglish ? 'App Theme' : 'Tema Aplikasi';
  String get arabicSize => isEnglish ? 'Arabic size' : 'Ukuran Arab';
  String get arabicTextSize =>
      isEnglish ? 'Arabic Text Size' : 'Ukuran Tulisan Arab';
  String get arabicTextSizeScope => isEnglish
      ? 'Duas, dhikr, prayer guide, 99 names'
      : 'Doa, dzikir, panduan salat, Asmaul Husna';
  String get arabicTextSizeNote => isEnglish
      ? 'For duas, dhikr, the prayer guide and the 99 names of Allah. '
            'The Qur\'an has its own size, on the page where you read it.'
      : 'Untuk doa, dzikir, panduan salat, dan Asmaul Husna. '
            'Al-Qur\'an punya ukuran sendiri di halaman bacanya.';
  String get lightTheme => isEnglish ? 'Light' : 'Terang';
  String get darkTheme => isEnglish ? 'Dark' : 'Gelap';
  String get systemTheme => isEnglish ? 'System' : 'Sistem';
  String appVersion(String version) =>
      '${isEnglish ? 'Version' : 'Versi'} $version'.trim();
  String get copyForBugReport => isEnglish
      ? 'Tap to copy the details for a bug report, without your city'
      : 'Ketuk untuk menyalin info laporan bug, tanpa nama kotamu';
  String get copiedForBugReport => isEnglish
      ? 'Copied: version, phone and prayer time settings'
      : 'Disalin: versi, HP, dan pengaturan waktu salat';
  String get checkForNewerVersion =>
      isEnglish ? 'Check for a newer version' : 'Cek versi terbaru';
  String get checkForNewerVersionNote => isEnglish
      ? 'Asks solatify.my.id only when you tap here'
      : 'Bertanya ke solatify.my.id hanya saat diketuk';
  String get checkingVersion => isEnglish ? 'Checking...' : 'Mengecek...';
  String get newestVersionInUse => isEnglish
      ? 'You have the newest version.'
      : 'Kamu sudah memakai versi terbaru.';
  String newerVersion(String version) => isEnglish
      ? 'Version $version is available'
      : 'Versi $version sudah tersedia';
  String get newerVersionNote => isEnglish
      ? 'Tap to open the download page. Your data stays when you install it '
            'over this version.'
      : 'Ketuk untuk membuka halaman unduhan. Datamu tetap ada saat dipasang '
            'di atas versi ini.';
  String get versionCheckOffline => isEnglish
      ? 'No internet connection. Tap to try again.'
      : 'Tidak ada koneksi internet. Ketuk untuk mencoba lagi.';
  String get versionCheckSignIn => isEnglish
      ? 'This Wi-Fi may ask you to sign in first. Open your browser, sign in, '
            'then tap to try again.'
      : 'Wi-Fi ini mungkin meminta kamu masuk dulu. Buka browser, selesaikan '
            'proses masuk, lalu ketuk untuk mencoba lagi.';
  String get versionCheckFailed => isEnglish
      ? 'The website did not answer. Tap to try again.'
      : 'Situs belum bisa dihubungi. Ketuk untuk mencoba lagi.';
  String openInBrowser(String address) => isEnglish
      ? 'Could not open the browser. The address is $address'
      : 'Browser tidak bisa dibuka. Alamatnya $address';
  String get correctionsInMinutes =>
      isEnglish ? 'Corrections in minutes' : 'Koreksi dalam menit';
  String get scheduleTimezone =>
      isEnglish ? 'Time zone of the schedule' : 'Zona waktu jadwal';
  String get phoneTimezone =>
      isEnglish ? 'Time zone of the phone' : 'Zona waktu HP';
  String get cancel => isEnglish ? 'Cancel' : 'Batal';
  String get save => isEnglish ? 'Save' : 'Simpan';
  String get minutes => isEnglish ? 'minutes' : 'menit';
  String get adjustOffsetHint => isEnglish
      ? 'The standard time follows the calculation method, including any '
            'safety margin (ihtiyat) it adds. Only adjust it to match your '
            'local mosque.'
      : 'Waktu standar mengikuti metode perhitungan, termasuk ihtiyat (waktu '
            'kehati-hatian) bila metodenya memakainya. Ubah hanya untuk '
            'menyamakan dengan masjid setempat.';
  String get offsetNegativeHint => isEnglish
      ? 'Use negative values to make it earlier.'
      : 'Gunakan nilai minus untuk memajukan waktu.';
  String get prayerOffsetLimitHint =>
      isEnglish ? 'Range: ±60 minutes.' : 'Batas: ±60 menit.';
  String get prayerTimesSettings => isEnglish ? 'PRAYER TIMES' : 'WAKTU SALAT';
  String get calendarAndTrackerSettings =>
      isEnglish ? 'CALENDAR AND TRACKER' : 'KALENDER DAN TRACKER';
  String get languageAndLookSettings =>
      isEnglish ? 'LANGUAGE AND APPEARANCE' : 'BAHASA DAN TAMPILAN';
  String get prayerTimeCorrection =>
      isEnglish ? 'Prayer Time Correction' : 'Koreksi Waktu Salat';
  String get noCorrections => isEnglish ? 'No corrections' : 'Tanpa koreksi';
  String get chooseCity => isEnglish ? 'Choose a city' : 'Pilih kota';
  String get changeLocation => isEnglish ? 'Change Location' : 'Ubah Lokasi';
  String get otherCity => isEnglish ? 'Another city' : 'Kota lain';
  String get chooseOtherCity =>
      isEnglish ? 'Choose another city' : 'Pilih kota lain';
  String get seeOtherCity => isEnglish
      ? 'See the prayer times of another city'
      : 'Lihat waktu salat di kota lain';
  String seeOtherCityNote(String city) => isEnglish
      ? 'For family far away or a journey ahead. The adhan keeps following '
            '$city.'
      : 'Untuk keluarga di tempat jauh atau rencana perjalanan. Adzan tetap '
            'mengikuti $city.';
  String changeOtherCity(String city) =>
      isEnglish ? 'Choose another city than $city' : 'Ganti $city';
  String removeOtherCity(String city) =>
      isEnglish ? 'Remove $city' : 'Hapus $city';
  String otherCityRemoved(String city) => isEnglish
      ? '$city removed from the schedule'
      : '$city dihapus dari jadwal';
  String timeThere(String time, {String? date}) => isEnglish
      ? 'It is $time there now${date == null ? '' : ', $date'}'
      : 'Di sana sekarang pukul $time${date == null ? '' : ', $date'}';

  /// How the times of another city were worked out.
  String otherCityMethod(String method, {String? commonIn}) =>
      switch (commonIn) {
        final country? when isEnglish =>
          'By the method $method, which many people in '
              '${_inEnglishSentence(country)} use.',
        final country? =>
          'Dihitung dengan metode $method, yang banyak dipakai di $country.',
        null when isEnglish => 'By the same method as your city: $method.',
        null => 'Dihitung dengan metode yang sama seperti kotamu: $method.',
      };
  String otherCityOfficialMethod(String method, String country) => isEnglish
      ? 'By the method $method, which follows the official timetable of '
            '${_inEnglishSentence(country)}.'
      : 'Dihitung dengan metode $method, yang mengikuti jadwal resmi di '
            '$country.';
  String otherCityClosestMethod(String method, Timetable timetable) => isEnglish
      ? 'By the method $method, the closest to the timetable of '
            '${_publisher(timetable)}.'
      : 'Dihitung dengan metode $method, yang paling dekat dengan jadwal '
            '${_publisher(timetable)}.';
  String hanafiAsrThere(String time) => isEnglish
      ? 'By the Hanafi school, common there, Asr begins at $time.'
      : 'Menurut mazhab Hanafi, yang umum di sana, Ashar dimulai pukul $time.';
  String get otherCityWithoutCorrections => isEnglish
      ? 'Your corrections in minutes are not included.'
      : 'Koreksi menit yang kamu atur tidak ikut dihitung.';
  String get otherCityShortNight => isEnglish
      ? 'The nights there are short in this season, so Fajr and Isha depend on '
            'a rule. Mosques there may use other times.'
      : 'Malam di sana sedang pendek, jadi waktu Subuh dan Isya bergantung '
            'pada aturan perhitungan. Masjid di sana bisa memakai waktu lain.';
  String otherCityWithoutTimes(String city) => isEnglish
      ? 'On this date the sun in $city does not rise or set as usual, so the '
            'times cannot be calculated. Ask a mosque there for its timetable.'
      : 'Pada tanggal ini matahari di $city tidak terbit atau terbenam seperti '
            'biasa, jadi waktunya tidak bisa dihitung. Tanyakan jadwalnya ke '
            'masjid di sana.';
  String adhanFollows(String city) => isEnglish
      ? 'The adhan and the reminders keep following $city.'
      : 'Adzan dan pengingat tetap mengikuti $city.';
  String get prayerSchedule => isEnglish ? 'Prayer Schedule' : 'Jadwal Salat';
  String get today => isEnglish ? 'Today' : 'Hari ini';
  String get monthSchedule => isEnglish ? 'Month schedule' : 'Jadwal sebulan';
  String get calendarMonth => isEnglish ? 'Calendar' : 'Masehi';
  String get hijriMonth => isEnglish ? 'Hijri' : 'Hijriah';
  String get previousMonth => isEnglish ? 'Previous month' : 'Bulan sebelumnya';
  String get nextMonth => isEnglish ? 'Next month' : 'Bulan berikutnya';
  String get dateColumn => isEnglish ? 'Date' : 'Tgl';
  String get hijriColumn => 'H';
  String get shareAsPicture =>
      isEnglish ? 'Share as a picture' : 'Bagikan sebagai gambar';
  String get pictureNotShared => isEnglish
      ? 'The picture could not be shared. Please try again.'
      : 'Gambarnya belum bisa dibagikan. Coba lagi.';
  String hijriDatesNote(HijriMonths months) => isEnglish
      ? 'Hijri dates follow ${_hijriMonthsName(months)} and may differ by a day '
            'from the official announcement.'
      : 'Tanggal Hijriah mengikuti ${_hijriMonthsName(months)} dan bisa berbeda 1 '
            'hari dari penetapan resmi pemerintah.';
  String calculatedWith(String method) => isEnglish
      ? 'Calculated by the Solatify app with the method $method. Where it '
            'differs, follow your local mosque.'
      : 'Dihitung aplikasi Solatify dengan metode $method. Bila berbeda, '
            'ikuti jadwal masjid setempat.';
  String get hanafiAsr =>
      isEnglish ? 'Asr by the Hanafi school.' : 'Ashar menurut mazhab Hanafi.';
  String get greeting => isEnglish ? 'Peace be upon you' : 'Assalamu’alaikum';
  String get preparingPrayerSchedule =>
      isEnglish ? 'Preparing prayer schedule' : 'Menyiapkan jadwal salat';
  String get noPrayerTimesTitle => isEnglish
      ? 'Prayer times cannot be calculated here'
      : 'Waktu salat tidak bisa dihitung di sini';
  String noPrayerTimesToday(String city) => isEnglish
      ? 'Today the sun in $city $_sunAsUsualEn'
      : 'Hari ini matahari di $city $_sunAsUsualId';
  String noPrayerTimesFromTomorrow(String city) => isEnglish
      ? 'From tomorrow the sun in $city $_sunAsUsualEn'
      : 'Mulai besok matahari di $city $_sunAsUsualId';
  String noPrayerTimesOnDate(String city) => isEnglish
      ? 'On this date the sun in $city $_sunAsUsualEn'
      : 'Pada tanggal ini matahari di $city $_sunAsUsualId';
  String get qiblaFromHere =>
      isEnglish ? 'Your position now' : 'Posisimu saat ini';
  String get qiblaFindingPosition =>
      isEnglish ? 'Finding your position' : 'Mencari posisimu';
  String get qiblaDiffersNearKaaba => isEnglish
      ? 'Around Makkah the direction of the qibla differs from one place to '
            'the next.'
      : 'Di sekitar Makkah arah kiblat berbeda dari satu tempat ke tempat '
            'lain.';
  String qiblaPhoneIsElsewhere(String city) => isEnglish
      ? 'Your phone does not seem to be in $city now.'
      : 'HP-mu tampaknya sedang tidak di $city.';
  String qiblaHoldsFor(String city) => isEnglish
      ? 'This direction holds for $city.'
      : 'Arah ini berlaku untuk $city.';
  String get qiblaNeedsPosition => isEnglish
      ? 'Solatify needs the position of your phone to point the way. Until '
            'then, follow the direction in the nearest mosque.'
      : 'Solatify perlu posisi HP-mu untuk menunjukkannya. Sementara itu, '
            'ikuti arah di masjid terdekat.';
  String get qiblaPositionNotFound =>
      isEnglish ? 'Your position was not found' : 'Posisimu belum ditemukan';
  String get qiblaPositionRough =>
      isEnglish ? 'Your position is too rough' : 'Posisimu masih terlalu kasar';
  String get qiblaTryOutside => isEnglish
      ? 'Try again near a window or outside. Until then, follow the '
            'direction in the nearest mosque.'
      : 'Coba lagi di dekat jendela atau di luar ruangan. Sementara itu, '
            'ikuti arah di masjid terdekat.';
  String get qiblaAllowPrecise => isEnglish
      ? 'Allow Solatify the precise location in your phone\'s settings. Until '
            'then, follow the direction in the nearest mosque.'
      : 'Izinkan lokasi yang akurat untuk Solatify di pengaturan HP. '
            'Sementara itu, ikuti arah di masjid terdekat.';
  String get qiblaMeasureAgain =>
      isEnglish ? 'Find my position again' : 'Cari posisi lagi';
  String get qiblaOpenPhoneSettings =>
      isEnglish ? 'Open Settings' : 'Buka Pengaturan';
  // The qibla and the mosques use the same city as the times.
  static const _sunAsUsualEn =
      'does not rise or set as usual, so no adhan will sound. Follow the '
      'timetable of your local mosque. If it uses the times of another city, '
      'you can choose that city here, but the qibla and the list of mosques '
      'will then follow that city too.';
  static const _sunAsUsualId =
      'tidak terbit atau tidak terbenam seperti biasa, jadi adzan tidak '
      'berbunyi. Ikuti jadwal masjid setempat. Kalau masjid memakai jadwal '
      'kota lain, kota itu bisa dipilih di sini, tetapi arah kiblat dan '
      'daftar masjid juga akan ikut kota itu.';
  String get prayerTimeUnknown => isEnglish
      ? 'The sun is too low to calculate it. Follow your local mosque.'
      : 'Matahari terlalu rendah untuk menghitungnya. Ikuti masjid setempat.';
  String headingToPrayer(String prayerName) =>
      isEnglish ? 'Heading to $prayerName' : 'Menuju $prayerName';
  String get countdownWaiting => isEnglish
      ? 'Countdown will appear after the schedule is ready'
      : 'Countdown akan muncul setelah jadwal siap';
  String currentPrayerTime(String prayerName) => isEnglish
      ? 'Current prayer time: $prayerName'
      : 'Saat ini waktu $prayerName';

  /// A box to tick for [prayerName], read out before "checked".
  String prayerPrayed(String prayerName) =>
      isEnglish ? '$prayerName prayed' : 'Sudah salat $prayerName';
  String trackerPrayerNotYet(String key, String from) => isEnglish
      ? 'It is not time for ${prayerName(key)} yet. You can check it from $from.'
      : '${prayerName(key)} belum masuk waktu. Bisa ditandai mulai $from.';
  String get ishaLastNight => isEnglish ? 'Last night\'s Isha' : 'Isya semalam';
  String get trackerIshaLastNight => isEnglish
      ? 'For last night\'s Isha, choose Yesterday above.'
      : 'Untuk Isya semalam, pilih Kemarin di atas.';
  String fajrEndedAtSunrise(String time) => isEnglish
      ? 'Fajr ended at sunrise, $time'
      : 'Waktu Subuh berakhir saat Terbit, $time';
  String get remainingTime => isEnglish ? 'Remaining time' : 'Sisa waktu';
  String get islamicContent => isEnglish ? 'Islamic Content' : 'Konten Islami';
  String get dailyTip => isEnglish ? 'Daily Tip' : 'Tip Harian';
  String get contentMenu => isEnglish ? 'Content Menu' : 'Menu Konten';
  String get failedToLoadTip =>
      isEnglish ? 'Failed to load tip' : 'Gagal memuat tip';
  String get seeAllTips => isEnglish ? 'See All Tips' : 'Lihat Semua Tips';
  String get dhikr => isEnglish ? 'Dhikr' : 'Dzikir';
  String get dhikrMorningTab => isEnglish ? 'Morning' : 'Pagi';
  String get dhikrEveningTab => isEnglish ? 'Evening' : 'Petang';
  String get dhikrAfterPrayerTab => isEnglish ? 'After prayer' : 'Usai salat';
  String get dhikrAfterPrayerNote => isEnglish
      ? 'The counts start again from 0 at every prayer time.'
      : 'Hitungan mulai lagi dari 0 di setiap waktu salat.';
  String get countThisDhikr =>
      isEnglish ? 'Count this dhikr' : 'Hitung dzikir ini';
  String get dhikrTallyTab => isEnglish ? 'Counter' : 'Penghitung';
  String get tapToCount =>
      isEnglish ? 'Tap to count' : 'Ketuk untuk menghitung';

  /// What a screen reader calls the large button of the free counter.
  String get tallyCount => isEnglish ? 'Count' : 'Hitung';
  String get tallyGoal => isEnglish ? 'Goal' : 'Sasaran';
  String get tallyNoGoal => isEnglish ? 'No goal' : 'Tanpa sasaran';
  String get tallyOwnGoal => isEnglish ? 'Other...' : 'Lainnya...';
  String tallyOwnGoalOf(int goal) =>
      isEnglish ? 'Other: $goal' : 'Lainnya: $goal';
  String get tallyGoalField =>
      isEnglish ? 'How many times' : 'Berapa kali dibaca';
  String tallyOf(int goal) => isEnglish ? 'of $goal' : 'dari $goal';
  String tallyGoalReached(int goal) =>
      isEnglish ? 'Goal of $goal reached' : 'Sasaran $goal tercapai';
  String get tallyTakeBack => isEnglish ? 'Take 1 back' : 'Kurangi 1';
  String get tallyReset => isEnglish ? 'Start again' : 'Ulang dari 0';
  String get tallyWasReset =>
      isEnglish ? 'Counter set to 0' : 'Hitungan kembali ke 0';
  String get pageNotFoundTitle =>
      isEnglish ? 'Page not found' : 'Halaman tidak ditemukan';
  String get pageNotFoundMessage => isEnglish
      ? 'This link no longer leads anywhere in Solatify.'
      : 'Tautan ini tidak mengarah ke halaman mana pun di Solatify.';
  String get backToHome => isEnglish ? 'Back to Home' : 'Kembali ke Beranda';
  String get appErrorTitle =>
      isEnglish ? 'Something went wrong' : 'Terjadi sedikit kendala';
  String get appErrorMessage => isEnglish
      ? 'Please try again or reopen the app.'
      : 'Silakan coba lagi atau buka ulang aplikasi.';
  String get later => isEnglish ? 'Later' : 'Nanti';
  String get enable => isEnglish ? 'Enable' : 'Aktifkan';
  String get automaticAdhanNotifications =>
      isEnglish ? 'Automatic adhan notifications' : 'Notifikasi adzan otomatis';
  String get automaticAdhanNotificationsDescription => isEnglish
      ? 'Play adhan automatically at prayer time.'
      : 'Putar adzan otomatis saat masuk waktu salat.';
  String get notificationPerPrayerTitle =>
      isEnglish ? 'Active prayer times' : 'Waktu salat aktif';
  String get preNotificationReminder =>
      isEnglish ? 'Reminder before prayer' : 'Pengingat sebelum salat';
  String get suhoorReminder => isEnglish
      ? 'Suhoor reminder before Fajr, in Ramadan'
      : 'Pengingat sahur sebelum Subuh, selama Ramadan';
  String get suhoorRings =>
      isEnglish ? 'Ring like an alarm' : 'Berdering seperti alarm';
  String get suhoorRingsDescription => isEnglish
      ? 'With the alarm sound and volume of the phone, until stopped or for '
            '1 minute at most.'
      : 'Memakai bunyi dan volume alarm HP, sampai dihentikan atau paling '
            'lama 1 menit.';
  String get tryRinging => isEnglish ? 'Try the sound' : 'Coba bunyinya';
  String get stopRinging => isEnglish ? 'Stop' : 'Hentikan';
  String get ringTrialTitle =>
      isEnglish ? 'Trying the suhoor reminder' : 'Mencoba pengingat sahur';
  String get ringTrialBody => isEnglish
      ? 'This is how it rings before Fajr in Ramadan.'
      : 'Seperti ini bunyinya sebelum Subuh selama Ramadan.';
  String get extraRemindersTitle =>
      isEnglish ? 'OTHER REMINDERS' : 'PENGINGAT LAIN';
  String get extraRemindersNeedNotifications => isEnglish
      ? 'Turn on the adhan notifications above to use these.'
      : 'Aktifkan notifikasi adzan di atas untuk memakainya.';
  String extraReminderName(ExtraReminder reminder) => switch (reminder) {
    ExtraReminder.morningDhikr => isEnglish ? 'Morning dhikr' : 'Dzikir pagi',
    ExtraReminder.eveningDhikr => isEnglish ? 'Evening dhikr' : 'Dzikir petang',
    ExtraReminder.kahf => 'Surah Al-Kahf',
    ExtraReminder.voluntaryFast =>
      isEnglish ? 'Monday and Thursday fast' : 'Puasa Senin dan Kamis',
    ExtraReminder.yearlyFasts =>
      isEnglish
          ? 'Fasts of Arafah, Tasu\'a and Ashura'
          : 'Puasa Arafah, Tasua, dan Asyura',
    ExtraReminder.whiteDaysFast =>
      isEnglish ? 'Fast of the white days' : 'Puasa Ayyamul Bidh',
    ExtraReminder.khatam => khatamTitle,
    ExtraReminder.lastThird => lastThirdOfNight,
    ExtraReminder.prayerEnds =>
      isEnglish ? 'Before a prayer\'s time ends' : 'Sebelum waktu salat habis',
  };
  String extraReminderTime(ExtraReminder reminder) => switch (reminder) {
    ExtraReminder.morningDhikr =>
      isEnglish ? '30 minutes after Fajr' : '30 menit setelah Subuh',
    ExtraReminder.eveningDhikr =>
      isEnglish ? '30 minutes after Asr' : '30 menit setelah Ashar',
    ExtraReminder.kahf =>
      isEnglish
          ? 'On Friday, 3 hours before Dhuhr'
          : 'Hari Jumat, 3 jam sebelum Dzuhur',
    ExtraReminder.voluntaryFast =>
      isEnglish
          ? 'The evening before, 30 minutes after Maghrib. Not in Ramadan, on Eid or on the days of Tashriq.'
          : 'Malam sebelumnya, 30 menit setelah Magrib. Tidak saat Ramadan, hari raya, dan hari Tasyrik.',
    ExtraReminder.yearlyFasts =>
      isEnglish
          ? 'The evening before 9 Dhu al-Hijjah, 9 Muharram and 10 Muharram, 30 minutes after Maghrib'
          : 'Malam sebelum 9 Dzulhijjah, 9 Muharram, dan 10 Muharram, 30 menit setelah Magrib',
    ExtraReminder.whiteDaysFast =>
      isEnglish
          ? 'The evening before the 13th, 14th and 15th of a Hijri month, 30 minutes after Maghrib. Not in Ramadan or on the days of Tashriq.'
          : 'Malam sebelum tanggal 13, 14, dan 15 bulan Hijriah, 30 menit setelah Magrib. Tidak saat Ramadan dan hari Tasyrik.',
    ExtraReminder.khatam =>
      isEnglish
          ? 'On days when that day\'s part is not ticked yet'
          : 'Di hari yang bagiannya belum dicentang',
    ExtraReminder.lastThird =>
      isEnglish
          ? 'Every night, at its beginning or before Fajr'
          : 'Setiap malam, saat dimulai atau sebelum Subuh',
    ExtraReminder.prayerEnds =>
      isEnglish
          ? 'Only for a prayer you have not ticked yet. For Isha, before the middle of the night.'
          : 'Hanya untuk salat yang belum kamu tandai. Untuk Isya, sebelum pertengahan malam.',
  };
  String get lastThirdReminderTime => isEnglish
      ? 'Reminder for the last third'
      : 'Waktu pengingat sepertiga malam';
  String lastThirdReminderAt(int minutesBeforeFajr) {
    if (minutesBeforeFajr == 0) {
      return isEnglish ? 'At its beginning' : 'Saat dimulai';
    }
    return isEnglish
        ? '$minutesBeforeFajr minutes before Fajr'
        : '$minutesBeforeFajr menit sebelum Subuh';
  }

  String get prayerEndsReminderTime =>
      isEnglish ? 'Reminder before the time ends' : 'Waktu pengingat salat';
  String prayerEndsReminderAt(int minutes) =>
      isEnglish ? '$minutes minutes before' : '$minutes menit sebelumnya';

  String get khatamReminderNeedsTarget => isEnglish
      ? 'Set a target to finish on the Qur\'an page first.'
      : 'Buat target khatam dulu di halaman Qur\'an.';
  String get khatamReminderTime =>
      isEnglish ? 'Reminder time' : 'Jam pengingat khatam';
  String get notificationSoundMode =>
      isEnglish ? 'Notification sound' : 'Suara notifikasi';
  String get noReminder => isEnglish ? 'Off' : 'Mati';
  String get adhanSoundMode => isEnglish ? 'Adhan' : 'Adzan';
  String get beepSoundMode => isEnglish ? 'Short beep' : 'Beep pendek';
  String get silentSoundMode => isEnglish ? 'Silent' : 'Senyap';
  String adhanPlayingTitle(String prayerName) => prayerName.isEmpty
      ? (isEnglish ? 'Adhan' : 'Adzan')
      : (isEnglish ? '$prayerName adhan' : 'Adzan $prayerName');
  String get adhanPlayingStatus => isEnglish ? 'Playing' : 'Sedang diputar';
  String get stopAdhan => isEnglish ? 'Stop adhan' : 'Hentikan adzan';
  String get notificationPermissionError => isEnglish
      ? 'Notification permission could not be opened.'
      : 'Izin notifikasi belum bisa dibuka.';
  String get notificationPermissionSettingsHint => isEnglish
      ? 'Adjust Solatify notification permission from the system settings page.'
      : 'Atur izin notifikasi Solatify dari halaman pengaturan sistem.';
  String adhanProblemTitle(AdhanProblem problem, {required bool withAdhan}) {
    if (problem == AdhanProblem.notOnTime) {
      return withAdhan
          ? (isEnglish
                ? 'The adhan can come late or not sound'
                : 'Adzan bisa terlambat atau tidak berbunyi')
          : (isEnglish
                ? 'Prayer reminders can come late'
                : 'Pengingat salat bisa terlambat');
    }
    if (problem == AdhanProblem.softer) {
      return isEnglish
          ? 'The adhan can be softer than usual'
          : 'Adzan bisa lebih pelan dari biasanya';
    }
    if (problem == AdhanProblem.cutShort) {
      return isEnglish
          ? 'The adhan can stop before its end'
          : 'Adzan bisa berhenti sebelum selesai';
    }
    return withAdhan
        ? (isEnglish ? 'The adhan will not sound' : 'Adzan tidak akan berbunyi')
        : (isEnglish
              ? 'Prayer reminders will not appear'
              : 'Pengingat salat tidak akan muncul');
  }

  String adhanProblemReason(AdhanProblem problem) => switch (problem) {
    AdhanProblem.notificationsOff =>
      isEnglish
          ? 'Notifications of Solatify are off on this phone.'
          : 'Notifikasi Solatify tidak diizinkan di HP ini.',
    AdhanProblem.categoryOff =>
      isEnglish
          ? 'The category for prayer times is off in the notification settings of Solatify.'
          : 'Kategori waktu salat dimatikan di pengaturan notifikasi Solatify.',
    AdhanProblem.notOnTime =>
      isEnglish
          ? 'Solatify is not allowed to use exact alarms on this phone.'
          : 'Solatify tidak diizinkan memakai alarm tepat waktu di HP ini.',
    AdhanProblem.totalSilence =>
      isEnglish
          ? 'This phone is in "total silence", which also mutes alarms. The adhan uses the volume of alarms.'
          : 'HP ini sedang dalam mode "senyap total", yang juga membisukan alarm. Adzan memakai volume alarm.',
    AdhanProblem.alarmVolumeZero =>
      isEnglish
          ? 'The adhan uses the volume of alarms, and on this phone that is at zero.'
          : 'Adzan memakai volume alarm, dan di HP ini volume alarmnya nol.',
    AdhanProblem.cutShort =>
      isEnglish
          ? 'This phone restricts Solatify in the background and stops the adhan after about a minute. Lift the restriction under "Battery" on the settings page.'
          : 'HP ini membatasi Solatify di latar belakang dan menghentikan adzan setelah sekitar satu menit. Cabut pembatasannya di bagian "Baterai" pada halaman pengaturan.',
    AdhanProblem.softer =>
      isEnglish
          ? 'This phone restricts Solatify in the background. The adhan then uses the volume of notifications, and Fajr uses the recording of the other prayers. Lift the restriction under "Battery" on the settings page.'
          : 'HP ini membatasi Solatify di latar belakang. Adzan lalu memakai volume notifikasi, dan adzan Subuh memakai rekaman salat lain. Cabut pembatasannya di bagian "Baterai" pada halaman pengaturan.',
  };
  String adhanProblemFix(AdhanProblem problem) => switch (problem) {
    AdhanProblem.notificationsOff =>
      isEnglish ? 'Allow notifications' : 'Izinkan notifikasi',
    AdhanProblem.alarmVolumeZero =>
      isEnglish ? 'Set the volume' : 'Atur volume',
    AdhanProblem.categoryOff ||
    AdhanProblem.notOnTime ||
    AdhanProblem.totalSilence ||
    AdhanProblem.softer ||
    AdhanProblem.cutShort => isEnglish ? 'Open settings' : 'Buka pengaturan',
  };
  String adhanTurnOff({required bool withAdhan}) => withAdhan
      ? (isEnglish ? 'Turn the adhan off' : 'Matikan adzan')
      : (isEnglish ? 'Turn reminders off' : 'Matikan pengingat');
  String get notificationReliability =>
      isEnglish ? 'NOTIFICATION RELIABILITY' : 'KEANDALAN NOTIFIKASI';
  String get forceStopWarningTitle =>
      isEnglish ? 'Force stop limitation' : 'Batasan paksa berhenti';
  String get forceStopWarningMessage => isEnglish
      ? 'Android blocks all alarms after Force Stop. Reopen Solatify once to schedule prayer notifications again.'
      : 'Android memblokir semua alarm setelah aplikasi di-Paksa Berhenti. Buka Solatify sekali lagi untuk menjadwalkan notifikasi salat.';
  String get iosNotificationReliabilityMessage => isEnglish
      ? 'iOS can deliver scheduled prayer notifications when permission is enabled. If notifications stop appearing, reopen Solatify and check iOS notification settings.'
      : 'iOS dapat mengirim notifikasi salat terjadwal saat izin aktif. Jika notifikasi berhenti muncul, buka Solatify lagi dan cek pengaturan notifikasi iOS.';
  String get openNotificationPermission =>
      isEnglish ? 'Notification permission' : 'Izin notifikasi';
  String get openExactAlarmPermission =>
      isEnglish ? 'Exact alarm permission' : 'Izin alarm tepat waktu';
  String get openBatterySettings =>
      isEnglish ? 'Battery unrestricted' : 'Baterai tidak dibatasi';
  String get back => isEnglish ? 'Back' : 'Kembali';
  String get close => isEnglish ? 'Close' : 'Tutup';
  String get none => isEnglish ? 'None' : 'Tidak ada';
  String get notificationHealthTitle =>
      isEnglish ? 'Notification Health Center' : 'Pusat Kesehatan Notifikasi';
  String get notificationHealthEntryTitle =>
      isEnglish ? 'Notification Health Center' : 'Pusat Kesehatan Notifikasi';
  String get sendTestNotificationTitle =>
      isEnglish ? 'Send Test Notification' : 'Kirim Test Notifikasi';
  String get sendTestNotificationSubtitle => isEnglish
      ? 'Send a notification now and refresh prayer schedules.'
      : 'Kirim notifikasi sekarang dan segarkan jadwal salat.';
  String get sendTestNotificationInProgress => isEnglish
      ? 'Sending test notification...'
      : 'Mengirim test notifikasi...';
  String get notificationHealthStatus =>
      isEnglish ? 'Current Status' : 'Status Saat Ini';
  String get notificationHealthUnknown =>
      isEnglish ? 'Status unavailable' : 'Status belum tersedia';
  String get notificationHealthUnknownMessage => isEnglish
      ? 'Pull to refresh or reopen this page.'
      : 'Tarik untuk refresh atau buka ulang halaman ini.';
  String get notificationHealthRemindersOff =>
      isEnglish ? 'Prayer reminders are off' : 'Pengingat salat dimatikan';
  String get notificationHealthRemindersOffMessage => isEnglish
      ? 'Notifications are allowed, but no adhan will sound until you turn '
            'reminders on.'
      : 'Izin notifikasi sudah ada, tetapi adzan tidak akan berbunyi sampai '
            'pengingat dinyalakan.';
  String get notificationHealthTurnOn =>
      isEnglish ? 'Turn on prayer reminders' : 'Nyalakan pengingat salat';
  String get notificationHealthTurnedOn => isEnglish
      ? 'Prayer reminders are on.'
      : 'Pengingat salat sudah dinyalakan.';
  String get notificationHealthSchedule =>
      isEnglish ? 'Schedule History' : 'Riwayat Jadwal';
  String get notificationHealthPendingCount =>
      isEnglish ? 'Pending notifications' : 'Notifikasi tertunda';
  String get notificationHealthPendingIds =>
      isEnglish ? 'Pending IDs' : 'ID tertunda';
  String get notificationHealthLastScheduled =>
      isEnglish ? 'Last scheduled' : 'Terakhir dijadwalkan';
  String get notificationHealthScheduledCount =>
      isEnglish ? 'Scheduled count' : 'Jumlah terjadwal';
  String get notificationHealthLastFailed =>
      isEnglish ? 'Last failed' : 'Terakhir gagal';
  String get notificationHealthFailureReason =>
      isEnglish ? 'Failure reason' : 'Alasan gagal';
  String get notificationHealthActions =>
      isEnglish ? 'Recovery Actions' : 'Aksi Pemulihan';
  String get notificationHealthRefresh =>
      isEnglish ? 'Refresh status' : 'Cek ulang status';
  String get notificationHealthReschedule =>
      isEnglish ? 'Reschedule prayers' : 'Jadwalkan ulang salat';
  String get notificationHealthSendTest =>
      isEnglish ? 'Send test notification' : 'Kirim test notifikasi';
  String get notificationHealthOpenSystemSettings => isEnglish
      ? 'Open system notification settings'
      : 'Buka pengaturan notifikasi sistem';
  String get notificationHealthRescheduled => isEnglish
      ? 'Prayer notifications rescheduled.'
      : 'Notifikasi salat dijadwalkan ulang.';
  String get notificationHealthTestSent =>
      isEnglish ? 'Test notification sent.' : 'Test notifikasi dikirim.';
  String get notificationHealthSystemSettingsOpened =>
      isEnglish ? 'System settings opened.' : 'Pengaturan sistem dibuka.';
  String get notificationHealthActionFailed => isEnglish
      ? 'Action could not be completed.'
      : 'Aksi belum bisa diselesaikan.';
  String setPrayerOffset(String prayerName) =>
      isEnglish ? 'Adjust $prayerName time' : 'Atur koreksi waktu $prayerName';

  /// "the United Kingdom", but "France". Knows the countries for which there is
  /// a method to suggest.
  static String _inEnglishSentence(String country) =>
      country.startsWith('United ') || country == 'Netherlands'
      ? 'the $country'
      : country;

  String methodSuggestionTitle(String country, String method) => isEnglish
      ? 'Many people in ${_inEnglishSentence(country)} use $method. '
            'Use it for your times?'
      : 'Banyak orang di $country memakai $method. Pakai untuk jadwalmu?';
  String _publisher(Timetable timetable) => switch (timetable) {
    Timetable.oman =>
      isEnglish ? 'the Ministry of Endowments' : 'Kementerian Wakaf',
    Timetable.tokyoCamii => 'Tokyo Camii',
    Timetable.lakemba =>
      isEnglish ? 'Lakemba Mosque in Sydney' : 'Masjid Lakemba di Sydney',
  };
  String closestMethodTitle(
    String country,
    String method,
    Timetable timetable,
  ) {
    final whose = _publisher(timetable);
    return isEnglish
        ? 'In ${_inEnglishSentence(country)}, the $method method comes closest '
              'to the timetable of $whose. Use it for your times?'
        : 'Di $country, metode $method paling dekat dengan jadwal $whose. '
              'Pakai untuk jadwalmu?';
  }

  /// For a [method] written after the country's own published timetable. The
  /// answer "Use it" also sets what the sentence names.
  String ownTimetableTitle(
    String method, {
    bool hanafiAsr = false,
    bool shortNights = false,
  }) {
    final extras = [
      if (hanafiAsr) isEnglish ? 'Hanafi Asr' : 'Ashar mazhab Hanafi',
      if (shortNights)
        isEnglish ? 'its rule for short nights' : 'aturan malam pendeknya',
    ].join(isEnglish ? ' and ' : ' dan ');
    return isEnglish
        ? 'The $method method follows the official local timetable'
              '${extras.isEmpty ? '' : ', with $extras'}. '
              'Use it for your times?'
        : 'Metode $method mengikuti jadwal resmi setempat'
              '${extras.isEmpty ? '' : ', dengan $extras'}. '
              'Pakai untuk jadwalmu?';
  }

  String get methodSuggestionUse => isEnglish ? 'Use it' : 'Pakai';
  String methodChoiceTitle(String country) => isEnglish
      ? 'Mosques in ${_inEnglishSentence(country)} use different times'
      : 'Masjid di $country memakai jadwal yang berbeda-beda';
  String get methodChoiceNote => isEnglish
      ? 'Pick the method that comes closest to your local mosque.'
      : 'Pilih metode yang paling dekat dengan jadwal masjid setempat.';
  String get nearLondonTimetable => isEnglish
      ? 'Close to the London Unified Prayer Timetable'
      : 'Mendekati London Unified Prayer Timetable';
  String keepMethod(String method) =>
      isEnglish ? 'Keep $method' : 'Tetap $method';
  String get otherZoneTitle => isEnglish
      ? 'Your phone is in another time zone'
      : 'HP-mu ada di zona waktu lain';
  String otherZoneNote(String city) => isEnglish
      ? 'The prayer times and the adhan still follow $city.'
      : 'Jadwal salat dan adzan masih mengikuti $city.';
  String keepPlace(String city) => isEnglish ? 'Keep $city' : 'Tetap $city';
  String get undo => isEnglish ? 'Undo' : 'Urungkan';
  String get retry => isEnglish ? 'Retry' : 'Coba lagi';
  String get ramadanFastTitle => isEnglish ? 'Ramadan Fast' : 'Puasa Ramadan';
  String get fasted => isEnglish ? 'Fasted' : 'Puasa';
  String get notFasted => isEnglish ? 'Did not fast' : 'Tidak puasa';
  String get missedFastReasonLabel =>
      isEnglish ? 'Reason (optional)' : 'Alasan (boleh dikosongkan)';
  String missedFastReason(String key) => switch (key) {
    'illness' => isEnglish ? 'Illness' : 'Sakit',
    'travel' => isEnglish ? 'Travel' : 'Perjalanan',
    'menstruation' => isEnglish ? 'Menstruation' : 'Haid',
    _ => isEnglish ? 'Other' : 'Lainnya',
  };
  String get owedFastsTitle => isEnglish ? 'Fasts to Make Up' : 'Utang Puasa';
  String get owedFastsSubtitle => isEnglish
      ? 'Ramadan fasts you still want to make up.'
      : 'Puasa Ramadan yang masih ingin kamu ganti.';
  String owedFasts(int count) => switch (count) {
    0 => isEnglish ? 'No fasts to make up' : 'Tidak ada utang puasa',
    1 => isEnglish ? '1 fast to make up' : 'Utang puasa: 1 hari',
    _ => isEnglish ? '$count fasts to make up' : 'Utang puasa: $count hari',
  };
  String get madeUpOneFast => isEnglish ? 'Made one up' : 'Sudah ganti 1 hari';
  String madeUpOneFastDone(int left) => isEnglish
      ? (left == 0 ? 'All made up' : '$left left')
      : (left == 0 ? 'Semua sudah diganti' : 'Tersisa $left hari');
  String get setOwedFasts => isEnglish ? 'Set the number' : 'Ubah jumlah';
  String get owedFastsField => isEnglish ? 'Number of days' : 'Jumlah hari';
  String get owedFastsNote => isEnglish
      ? 'Days marked "Did not fast" are added here. You can change the '
            'number at any time.'
      : 'Hari yang ditandai "Tidak puasa" ditambahkan ke sini. Jumlahnya '
            'bisa kamu ubah kapan saja.';
  String get owedPrayersTitle =>
      isEnglish ? 'Prayers to Make Up' : 'Utang Salat';
  String get owedPrayersSubtitle => isEnglish
      ? 'Missed prayers you still want to make up.'
      : 'Salat terlewat yang masih ingin kamu qadha.';
  String owedPrayers(int count) => switch (count) {
    0 => isEnglish ? 'No prayers to make up' : 'Tidak ada utang salat',
    1 => isEnglish ? '1 prayer to make up' : 'Utang salat: 1',
    _ => isEnglish ? '$count prayers to make up' : 'Utang salat: $count',
  };
  String get madeUpOnePrayer => isEnglish ? 'Made one up' : 'Sudah qadha 1';
  String madeUpOnePrayerDone(String prayer, int left) => isEnglish
      ? (left == 0 ? '$prayer: all made up' : '$prayer: $left left')
      : (left == 0 ? '$prayer: semua sudah diqadha' : '$prayer: tersisa $left');
  String get owedPrayersNote => isEnglish
      ? 'You set the numbers. Prayers not marked in the tracker are not added '
            'here.'
      : 'Jumlahnya kamu yang tentukan. Salat yang belum ditandai di tracker '
            'tidak ditambahkan ke sini.';
  String get khatamTitle => isEnglish ? 'Finish the Qur\'an' : 'Target khatam';
  String get khatamStart =>
      isEnglish ? 'Set a target to finish' : 'Buat target khatam';
  String get khatamStartNote => isEnglish
      ? 'Spread the 30 juz over the days you choose.'
      : 'Bagi 30 juz ke dalam hari yang dipilih.';
  String get khatamWhen =>
      isEnglish ? 'When do you want to finish?' : 'Ingin khatam kapan?';
  String adhanCanSoundAgain(String date) => isEnglish
      ? 'The adhan can sound again from $date. Open Solatify shortly before.'
      : 'Adzan bisa berbunyi lagi mulai $date. Buka Solatify menjelang '
            'tanggal itu.';
  String khatamDays(int days) => isEnglish ? '$days days' : '$days hari';
  String get khatamEndOfRamadan =>
      isEnglish ? 'By the end of Ramadan' : 'Sampai akhir Ramadan';
  String khatamUntil(String date) => isEnglish ? 'Until $date' : 'Sampai $date';
  String khatamToday(String juz) =>
      isEnglish ? 'Today: juz $juz' : 'Hari ini: juz $juz';
  String khatamPartUntil(String juz, String date) =>
      isEnglish ? 'Juz $juz, until $date' : 'Juz $juz, sampai $date';
  String get khatamTodayDone =>
      isEnglish ? 'Today\'s part is done' : 'Bagian hari ini selesai';
  String khatamLeft(int juz) => isEnglish ? '$juz juz left' : 'Sisa $juz juz';
  String get khatamComplete =>
      isEnglish ? 'All 30 juz are done' : '30 juz sudah selesai';
  String khatamProgress(int done) =>
      isEnglish ? '$done of 30 juz' : '$done dari 30 juz';
  String get khatamChange => isEnglish ? 'Change target' : 'Ubah target';
  String get khatamNew => isEnglish ? 'New target' : 'Target baru';
  String get khatamRemove => isEnglish ? 'Remove target' : 'Hapus target';
  String get khatamRemoved =>
      isEnglish ? 'Target removed' : 'Target khatam dihapus';
  String get khatamOptions => isEnglish ? 'Target options' : 'Opsi target';
  String khatamJuzDone(int juz) =>
      isEnglish ? 'Juz $juz is done' : 'Juz $juz selesai';
  String get share => isEnglish ? 'Share' : 'Bagikan';
  String get shareVerse => isEnglish ? 'Share verse' : 'Bagikan ayat';
  String get shareDua => isEnglish ? 'Share dua' : 'Bagikan doa';
  String get textCopied => isEnglish ? 'Text copied' : 'Teks disalin';
  String sourceIs(String source) =>
      isEnglish ? 'Source: $source' : 'Sumber: $source';
  String get searchQuran => isEnglish
      ? 'Search a surah, Arabic or 2:255'
      : 'Cari surah, isi ayat, atau 2:255';
  String get searchingVerses =>
      isEnglish ? 'Searching the verses...' : 'Mencari di isi ayat...';
  String versesFound(int count) =>
      isEnglish ? 'In the verses: $count' : 'Di isi ayat: $count hasil';
  String surahHasVerses(String surah, int count) => isEnglish
      ? 'Surah $surah has $count verses'
      : 'Surah $surah punya $count ayat';
  String surahLacksVerse(int verse) => isEnglish
      ? 'There is no verse $verse in it.'
      : 'Tidak ada ayat $verse di dalamnya.';
  String get nothingFound => isEnglish ? 'Nothing found' : 'Tidak ditemukan';
  String nothingFoundFor(String query) => isEnglish
      ? 'Nothing matches "$query". Try a surah name, its meaning, a number '
            '1–114, or a word of the verse in Arabic.'
      : 'Tidak ada yang cocok dengan "$query". Coba nama surah, artinya, '
            'nomor 1–114, atau kata lain dari isi ayat.';
  String verseOf(String surah, int verse) =>
      isEnglish ? 'Surah $surah, verse $verse' : 'Surah $surah, ayat $verse';
  String savedVerseRemoved(String surah, int verse) => isEnglish
      ? 'Surah $surah, verse $verse is no longer saved'
      : 'Surah $surah, ayat $verse dihapus dari simpanan';
  String get sajdahVerse => isEnglish ? 'Verse of prostration' : 'Ayat sajdah';
  String get sajdahVerseNote => isEnglish
      ? 'Solatify marks 15 verses of prostration, from the list of Tanzil '
            '(tanzil.net). Scholars differ on some of them.'
      : 'Solatify menandai 15 ayat sajdah menurut daftar Tanzil (tanzil.net). '
            'Para ulama berbeda pendapat tentang beberapa di antaranya.';
  String get goToVerse => isEnglish ? 'Go to verse' : 'Pindah ke ayat';
  String get verseNumber => isEnglish ? 'Verse number' : 'Nomor ayat';
  String get noTransliterationOffline => isEnglish
      ? 'Not in the offline copy. Open this surah again with internet to get it.'
      : 'Tidak ada di salinan offline. Buka lagi surah ini dengan internet untuk '
            'mendapatkannya.';

  String get noEnglishOffline => isEnglish
      ? 'The offline copy is in Indonesian. Open this surah again with internet '
            'to get English.'
      : 'Salinan offline berbahasa Indonesia. Buka lagi surah ini dengan '
            'internet untuk mendapatkan bahasa Inggris.';

  /// For readers in English, while a surah is in Indonesian.
  String get gettingEnglish => isEnglish
      ? 'Shown in Indonesian while the English translation is loading.'
      : 'Ditampilkan dalam bahasa Indonesia selama terjemahan Inggris dimuat.';
  String get englishNotLoaded => isEnglish
      ? 'Shown in Indonesian: English could not be loaded. It needs internet '
            'once.'
      : 'Ditampilkan dalam bahasa Indonesia: bahasa Inggris gagal dimuat. '
            'Perlu internet sekali.';

  String reciteFrom(int verse) =>
      isEnglish ? 'Play from verse $verse' : 'Putar dari ayat $verse';

  String get repeatVerses => isEnglish ? 'Repeat verses' : 'Ulangi ayat';
  String get repeatVersesNote => isEnglish
      ? 'To memorise or revise: the recitation starts again until you stop it.'
      : 'Untuk hafalan atau murajaah: murotal diputar lagi sampai dihentikan.';
  String get firstVerse => isEnglish ? 'From' : 'Dari';
  String get lastVerse => isEnglish ? 'To' : 'Sampai';
  String get wholeSurah => isEnglish ? 'Whole surah' : 'Seluruh surah';
  String get startRepeating => isEnglish ? 'Play' : 'Putar';
  String repeating(({int first, int last}) verses) {
    final (:first, :last) = verses;
    if (first == last) return isEnglish ? 'on repeat' : 'diulang';
    return isEnglish ? 'repeating $first–$last' : 'ulang $first–$last';
  }

  String get nextSurah =>
      isEnglish ? 'Go on with the next surah' : 'Lanjut ke surah berikutnya';
  String get nextSurahNote => isEnglish
      ? 'When a surah ends, the recitation goes on, up to An-Nas.'
      : 'Setelah satu surah selesai, murotal berlanjut, sampai An-Nas.';

  String get sleepTimer => isEnglish ? 'Sleep timer' : 'Timer tidur';
  String get sleepTimerNote => isEnglish
      ? 'The recitation ends by itself after this time, when the verse is '
            'finished.'
      : 'Murotal berhenti sendiri setelah waktu ini, saat ayatnya selesai.';
  String sleepTimerNow(int minutesLeft) {
    if (minutesLeft == 0) {
      return isEnglish
          ? 'It ends after this verse.'
          : 'Sekarang: berhenti setelah ayat ini.';
    }
    final unit = isEnglish && minutesLeft == 1 ? 'minute' : minutes;
    return isEnglish
        ? 'Now: $minutesLeft $unit left.'
        : 'Sekarang: $minutesLeft $unit lagi.';
  }

  String get sleepTimerMinutes => isEnglish ? 'Minutes' : 'Menit';
  String get sleepTimerStart => isEnglish ? 'Start' : 'Mulai';
  String get sleepTimerOff => isEnglish ? 'Turn off' : 'Matikan';
  String stopsIn(int minutesLeft) {
    if (minutesLeft == 0) {
      return isEnglish ? 'stops after this verse' : 'berhenti setelah ayat ini';
    }
    return isEnglish
        ? 'stops in $minutesLeft min'
        : 'berhenti $minutesLeft menit lagi';
  }

  String get excusedDaysSetting =>
      isEnglish ? 'Menstruation and postnatal days' : 'Hari haid dan nifas';
  String get excusedDaysSettingNote => isEnglish
      ? 'Adds a button to the Worship Tracker, so these days do not count and '
            'do not break your streak.'
      : 'Menambah tombol di Tracker Ibadah, supaya hari itu tidak dihitung '
            'dan tidak memutus streak.';
  String get excusedDayMark =>
      isEnglish ? 'Menstruation or postnatal' : 'Haid atau nifas';
  String get excusedDaySheetNote => isEnglish
      ? 'These days are not counted and do not break your streak. The mark '
            'stays on this phone and in your own backup file.'
      : 'Hari ini tidak dihitung dan tidak memutus streak. Tandanya hanya '
            'tersimpan di HP ini dan di file cadanganmu sendiri.';
  String excusedFrom(String? date) => isEnglish
      ? 'From ${date ?? 'today'} until I say it is over'
      : 'Mulai ${date ?? 'hari ini'}, sampai saya tandai selesai';
  String excusedOnly(String? date) =>
      isEnglish ? 'Only ${date ?? 'today'}' : 'Hanya ${date ?? 'hari ini'}';
  String get excusedDayTitle => isEnglish ? 'Not counted' : 'Tidak dihitung';
  String get excusedDayMessage =>
      isEnglish ? 'Your streak is safe.' : 'Streak kamu tetap aman.';
  String excusedSince(String date) => isEnglish
      ? 'Menstruation or postnatal days since $date. New days are marked too, '
            'until you say it is over.'
      : 'Haid atau nifas sejak $date. Hari berikutnya ikut ditandai sampai '
            'kamu tandai selesai.';
  String get excusedSingleDay => isEnglish
      ? 'Marked as menstruation or postnatal. Prayers you did pray can still '
            'be ticked.'
      : 'Ditandai haid atau nifas. Salat yang kamu kerjakan tetap bisa '
            'dicentang.';
  String get excusedLastDay =>
      isEnglish ? 'This was the last day' : 'Ini hari terakhirnya';
  String get excusedRemove => isEnglish ? 'Remove the mark' : 'Hapus tanda';
  String get excusedFinished => isEnglish
      ? 'Done. Days after this one count again.'
      : 'Selesai. Hari sesudahnya dihitung lagi.';
  String get excusedRemoved => isEnglish ? 'Mark removed.' : 'Tanda dihapus.';
  String ramadanTitle(int day, {bool isTomorrow = false}) => isEnglish
      ? (isTomorrow ? 'Tomorrow is Ramadan day $day' : 'Ramadan day $day')
      : (isTomorrow ? 'Besok Ramadan hari ke-$day' : 'Ramadan hari ke-$day');
  String ramadanIftarIn(Duration left) => isEnglish
      ? 'Iftar in ${_timeLeft(left)}'
      : 'Berbuka ${_timeLeft(left)} lagi';
  String ramadanSuhoorEndsIn(Duration left) => isEnglish
      ? 'Suhoor ends in ${_timeLeft(left)}'
      : 'Sahur berakhir ${_timeLeft(left)} lagi';
  String get ramadanStartNote => isEnglish
      ? 'The official start may differ by a day. Change it in Settings, '
            'Hijri Date Adjustment.'
      : 'Awal Ramadan bisa berbeda 1 hari dari penetapan resmi. Ubah di '
            'Pengaturan, Penyesuaian Tanggal Hijriah.';

  String ramadanEndQuestion({required bool isTomorrow}) => isEnglish
      ? (isTomorrow
            ? 'Is tomorrow still a day of fasting?'
            : 'Is today still a day of fasting?')
      : (isTomorrow ? 'Besok masih puasa?' : 'Hari ini masih puasa?');
  String get ramadanEndHint => isEnglish
      ? 'Ramadan has 29 or 30 days. Go by the announcement where you live, so '
            'that the suhoor reminder, iftar and Eid are on the right day.'
      : 'Ramadan bisa 29 atau 30 hari. Ikuti penetapan di tempatmu, supaya '
            'pengingat sahur, waktu berbuka, dan Idul Fitri tepat harinya.';
  String get ramadanEndStillFasting =>
      isEnglish ? 'Still fasting' : 'Masih puasa';
  String ramadanEndIsEid({required bool isTomorrow}) => isEnglish
      ? (isTomorrow ? 'Tomorrow is Eid' : 'Today is Eid')
      : (isTomorrow ? 'Besok Idul Fitri' : 'Hari ini Idul Fitri');
  String ramadanEndAnswer(int days, {required bool isTomorrow}) {
    if (days == 30) {
      return isEnglish
          ? 'You chose: ${isTomorrow ? 'tomorrow' : 'today'} is still a day '
                'of fasting.'
          : 'Pilihanmu: ${isTomorrow ? 'besok' : 'hari ini'} masih puasa.';
    }
    return isEnglish
        ? 'You chose: ${isTomorrow ? 'tomorrow' : 'today'} is Eid al-Fitr.'
        : 'Pilihanmu: ${isTomorrow ? 'besok' : 'hari ini'} Idul Fitri.';
  }

  String get ramadanEndChange =>
      isEnglish ? 'Change the answer' : 'Ubah jawaban';

  String _timeLeft(Duration left) {
    final hours = left.inHours;
    final minutes = left.inMinutes % 60;
    if (hours == 0 && minutes == 0) {
      return isEnglish ? 'less than a minute' : 'kurang dari 1 menit';
    }
    return [
      if (hours > 0) isEnglish ? '$hours h' : '$hours jam',
      if (minutes > 0) isEnglish ? '$minutes min' : '$minutes menit',
    ].join(' ');
  }

  String ramadanSuhoorEnds(String time) => isEnglish
      ? 'Suhoor ends at Fajr: $time'
      : 'Sahur berakhir saat Subuh: $time';
  String ramadanIftar(String time) =>
      isEnglish ? 'Iftar at Maghrib: $time' : 'Berbuka saat Magrib: $time';

  /// Prayer name for a time on a given day: on Friday, Dhuhr is also
  /// Jumu'ah.
  String prayerNameOn(String key, DateTime when) =>
      key == 'dzuhur' && when.weekday == DateTime.friday
      ? dhuhrOnFriday
      : prayerName(key);
  String get dhuhrOnFriday => isEnglish ? 'Dhuhr (Jumu\'ah)' : 'Dzuhur (Jumat)';
  String get privacyTitle =>
      isEnglish ? 'Privacy and data' : 'Privasi dan data';
  String get privacyEntryNote => isEnglish
      ? 'What stays on this phone and what leaves it'
      : 'Apa yang tetap di HP ini dan apa yang keluar';
  String get adhanRecordingsTitle =>
      isEnglish ? 'Adhan recordings' : 'Rekaman adzan';
  String get adhanRecordingsEntryNote => isEnglish
      ? 'Who calls the adhan, and where the recordings come from'
      : 'Suara siapa dan dari mana asalnya';
  String get dataBackup => isEnglish ? 'BACKUP' : 'CADANGAN DATA';
  String get dataBackupNote => isEnglish
      ? 'Settings, prayer tracker, location and Qur\'an bookmarks, for a new phone or a reinstall.'
      : 'Pengaturan, tracker ibadah, lokasi, dan penanda Al-Qur\'an, untuk HP baru atau instal ulang.';
  String get backupData =>
      isEnglish ? 'Back up to a file' : 'Cadangkan ke file';
  String get neverBackedUp => isEnglish
      ? 'No backup yet. Back up before changing phones.'
      : 'Belum pernah dicadangkan. Cadangkan sebelum ganti HP.';
  String lastBackup(String date) =>
      isEnglish ? 'Last backup: $date' : 'Terakhir dicadangkan: $date';
  String get backupReminderTitle => isEnglish
      ? 'Keep a copy of your worship record'
      : 'Simpan salinan catatan ibadahmu';
  String get backupReminderNote => isEnglish
      ? 'This record is stored on this phone. With a backup file it is not '
            'lost when the phone breaks, is lost, or is replaced.'
      : 'Catatan ini tersimpan di HP ini. Dengan file cadangan, catatanmu '
            'tidak hilang saat HP rusak, hilang, atau diganti.';
  String get backupReminderLater => isEnglish ? 'Later' : 'Nanti saja';
  String get backupDone =>
      isEnglish ? 'The backup is saved.' : 'Cadangan sudah tersimpan.';
  String get changeNotSaved => isEnglish
      ? 'Could not save the change. Please try again.'
      : 'Perubahan gagal disimpan. Silakan coba lagi.';
  String get changeHasNoRoom => isEnglish
      ? 'Your phone is out of storage, so this was not saved. Free up some space, then try again.'
      : 'Ruang di HP sudah penuh, jadi ini tidak tersimpan. Kosongkan sedikit, lalu coba lagi.';
  String get phoneIsFull => isEnglish
      ? 'Your phone is out of storage. Free up some space, then try again.'
      : 'Ruang di HP sudah penuh. Kosongkan sedikit, lalu coba lagi.';
  String get backupFailed => isEnglish
      ? 'Could not create the backup.'
      : 'Cadangan belum bisa dibuat.';
  String get restoreData =>
      isEnglish ? 'Restore from a file' : 'Pulihkan dari file';
  String get restoreConfirm => isEnglish
      ? 'Your current settings, tracker, location and bookmarks will be replaced by the ones in the backup.'
      : 'Pengaturan, tracker, lokasi, dan penanda saat ini akan diganti dengan isi cadangan.';
  String get restoreAction => isEnglish ? 'Choose file' : 'Pilih file';
  String get restoreDone => isEnglish ? 'Data restored.' : 'Data dipulihkan.';
  String restoreError(BackupError error) => switch (error) {
    BackupError.notJson =>
      isEnglish
          ? 'That file could not be read.'
          : 'File itu tidak bisa dibaca.',
    BackupError.notSolatify =>
      isEnglish
          ? 'That file is not a Solatify backup.'
          : 'File itu bukan cadangan Solatify.',
    BackupError.newerVersion =>
      isEnglish
          ? 'That backup is from a newer Solatify. Update the app first.'
          : 'Cadangan itu dari Solatify versi lebih baru. Perbarui aplikasi dulu.',
  };
  String get sunrise => isEnglish ? 'Sunrise' : 'Terbit';
  String get sunriseNote => isEnglish
      ? 'End of Fajr time. Not a prayer time.'
      : 'Akhir waktu Subuh. Bukan waktu salat.';
  String get lastThirdOfNight =>
      isEnglish ? 'Last third of the night' : 'Sepertiga malam terakhir';
  String get lastThirdOfNightNote => isEnglish
      ? 'Until Fajr, the night counted from Maghrib.'
      : 'Sampai Subuh, malam dihitung dari Magrib.';

  String prayerName(String keyOrName) {
    switch (keyOrName.toLowerCase()) {
      case 'subuh':
        return isEnglish ? 'Fajr' : 'Subuh';
      case 'dzuhur':
      case 'dhuhr':
        return isEnglish ? 'Dhuhr' : 'Dzuhur';
      case 'ashar':
      case 'asr':
        return isEnglish ? 'Asr' : 'Ashar';
      case 'magrib':
      case 'maghrib':
        return isEnglish ? 'Maghrib' : 'Magrib';
      case 'isya':
      case 'isha':
        return isEnglish ? 'Isha' : 'Isya';
      default:
        return keyOrName;
    }
  }

  String get indonesiaLanguage => 'Bahasa Indonesia';
  String get englishLanguage => 'English';

  // Recitations kept on the phone.
  String keepRecitation(String surah, String size) => isEnglish
      ? 'Keep the recitation of $surah on this phone, $size'
      : 'Simpan murotal $surah di HP, $size';
  String stopRecitation(String surah, String progress) => isEnglish
      ? 'Stop the download of $surah, $progress'
      : 'Hentikan unduhan $surah, $progress';
  String goOnWithRecitation(String surah, String progress) => isEnglish
      ? 'Continue the download of $surah, $progress'
      : 'Lanjutkan unduhan $surah, $progress';
  String recitationIsKept(String surah) => isEnglish
      ? 'The recitation of $surah is on this phone'
      : 'Murotal $surah tersimpan di HP';
  String versesKept(int verses, int all) =>
      isEnglish ? '$verses of $all verses' : '$verses dari $all ayat';
  String get recitationWaits => isEnglish ? 'Queued' : 'Antre';
  String get recitationKept => isEnglish ? 'Saved' : 'Tersimpan';
  String get recitationsOnPhone =>
      isEnglish ? 'Recitation without internet' : 'Murotal tanpa internet';
  String surahCount(int count) =>
      isEnglish ? '$count ${count == 1 ? 'surah' : 'surahs'}' : '$count surah';
  String get deleteRecitation => isEnglish ? 'Delete' : 'Hapus';
  String deleteRecitationOf(String surah) =>
      isEnglish ? 'Delete the recitation of $surah' : 'Hapus murotal $surah';
  String deleteRecitationQuestion(String surah) =>
      isEnglish ? 'Delete the recitation of $surah?' : 'Hapus murotal $surah?';
  String get deleteRecitationNote => isEnglish
      ? 'With internet you can still listen to it, or download it again.'
      : 'Dengan internet kamu tetap bisa mendengarnya atau mengunduhnya lagi.';
  String get recitationBrokenOff => isEnglish
      ? 'The download stopped. Check your connection.'
      : 'Unduhan murotal terhenti. Periksa koneksi internet.';
  String get recitationHasNoRoom => isEnglish
      ? 'The recitation could not be saved. The phone may be full.'
      : 'Murotal tidak bisa disimpan. Mungkin ruang di HP sudah penuh.';

  String languageLabel(String value) =>
      value == 'en' ? englishLanguage : indonesiaLanguage;

  String themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return lightTheme;
      case ThemeMode.dark:
        return darkTheme;
      case ThemeMode.system:
        return systemTheme;
    }
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['id', 'en'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) {
    final languageCode = locale.languageCode == 'en' ? 'en' : 'id';
    // At once: an ordinary future would leave the first frame empty.
    return SynchronousFuture(AppLocalizations(Locale(languageCode)));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}
