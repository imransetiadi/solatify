import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_screen_scaffold.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';

/// Which data stays on the phone, which leaves it, when, and to whom.
///
/// Every server the app talks to must be named here; `privacy_screen_test`
/// checks that against the source code.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String t(String id, String en) => l.isEnglish ? en : id;

    Widget stays(IconData icon, String title, String text) =>
        SettingsTile(icon: icon, title: title, value: text);

    Widget leaves(
      IconData icon,
      String title, {
      required String when,
      required String what,
      required String to,
    }) => stays(
      icon,
      title,
      t(
        'Kapan: $when\nData: $what\nKe: $to',
        'When: $when\nData: $what\nTo: $to',
      ),
    );

    return SolatifyScreenScaffold(
      title: l.privacyTitle,
      backRoute: AppRoutes.settings,
      padding: EdgeInsets.zero,
      child: ListView(
        restorationId: 'list',
        padding: ResponsiveLayout.pagePadding(context).copyWith(
          top: ResponsiveLayout.itemGap,
          bottom: ResponsiveLayout.bottomSafeGap,
        ),
        children: [
          Text(
            t(
              'Solatify tidak memakai akun, iklan, atau pelacak.',
              'Solatify has no accounts, ads or trackers.',
            ),
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.body,
              height: 1.5,
            ),
          ),
          const SizedBox(height: ResponsiveLayout.sectionGap),
          SettingsSectionHeader(
            title: t('TETAP DI HP INI', 'STAYS ON THIS PHONE'),
            icon: Icons.phone_android_rounded,
            description: t(
              'Cadangan otomatis HP (Google atau iCloud) bisa ikut menyimpan '
                  'data aplikasi. Hal itu diatur di pengaturan HP.',
              "The phone's automatic backup (Google or iCloud) may include "
                  "app data. That is set in the phone's settings.",
            ),
          ),
          const SizedBox(height: ResponsiveLayout.itemGap),
          SettingsGroup(
            children: [
              stays(
                Icons.schedule_rounded,
                t('Jadwal salat dan pengingat', 'Prayer times and reminders'),
                t(
                  'Dihitung di HP ini, tanpa internet.',
                  'Worked out on this phone, without internet.',
                ),
              ),
              stays(
                Icons.fact_check_outlined,
                t('Catatan ibadah', 'Worship records'),
                t(
                  'Tracker salat, puasa, serta hari haid dan nifas.',
                  'Prayer tracker, fasting, and menstruation and postnatal '
                      'days.',
                ),
              ),
              stays(
                Icons.bookmark_border_rounded,
                t(
                  'Penanda Al-Qur\'an dan pengaturan',
                  'Qur\'an bookmarks and settings',
                ),
                t(
                  'Ayat tersimpan, terakhir dibaca, target khatam, dan '
                      'pilihan di aplikasi.',
                  'Saved verses, last read, the target to finish the Qur\'an, '
                      'and choices made in the app.',
                ),
              ),
            ],
          ),
          const SizedBox(height: ResponsiveLayout.sectionGap),
          SettingsSectionHeader(
            title: t('KELUAR DARI HP INI', 'LEAVES THIS PHONE'),
            icon: Icons.cloud_upload_outlined,
            description: t(
              'Seperti situs web, layanan ini juga melihat alamat internet '
                  '(IP) HP.',
              'Like any website, these services also see the internet (IP) '
                  'address of the phone.',
            ),
          ),
          const SizedBox(height: ResponsiveLayout.itemGap),
          SettingsGroup(
            children: [
              leaves(
                Icons.mosque_outlined,
                t('Masjid terdekat', 'Nearby mosques'),
                when: t(
                  'layar Masjid Terdekat dibuka',
                  'the Nearby Mosques screen is opened',
                ),
                what: t(
                  'lokasi yang dibulatkan, meleset sampai sekitar 80 m',
                  'the location, rounded by up to about 80 m',
                ),
                to: t(
                  'photon.komoot.io; bila gagal, overpass-api.de dan '
                      'overpass.private.coffee',
                  'photon.komoot.io; if that fails, overpass-api.de and '
                      'overpass.private.coffee',
                ),
              ),
              leaves(
                Icons.location_city_outlined,
                t('Nama kota', 'City name'),
                when: t(
                  'lokasi GPS dipakai untuk jadwal salat',
                  'the GPS location is used for prayer times',
                ),
                what: t(
                  'lokasi yang dibulatkan, meleset sampai sekitar 80 m',
                  'the location, rounded by up to about 80 m',
                ),
                to: t(
                  'layanan lokasi bawaan HP (Google atau Apple)',
                  "the phone's own location service (Google or Apple)",
                ),
              ),
              leaves(
                Icons.menu_book_outlined,
                t('Teks Al-Qur\'an', 'Qur\'an text'),
                when: t(
                  'surah dibuka pertama kali; setelah itu tersimpan di HP',
                  'a surah is opened for the first time; then it is kept on '
                      'the phone',
                ),
                what: t('nomor surah', 'the number of the surah'),
                to: 'quran-api-id.vercel.app',
              ),
              leaves(
                Icons.headphones_outlined,
                t('Murotal', 'Recitation'),
                when: t(
                  'murotal diputar atau diunduh; yang sudah diunduh '
                      'diputar dari HP',
                  'a recitation is played or downloaded; a downloaded one '
                      'is played from the phone',
                ),
                what: t('ayat itu', 'that verse'),
                to: 'cdn.islamic.network',
              ),
              leaves(
                Icons.map_outlined,
                t('Peta dan rute', 'Map and route'),
                when: t(
                  'tombol peta atau rute masjid diketuk',
                  'the map or route button of a mosque is tapped',
                ),
                what: t('letak masjid itu', 'where that mosque is'),
                to: 'Google Maps (www.google.com)',
              ),
              leaves(
                Icons.system_update_rounded,
                t('Cek versi terbaru', 'Check for a newer version'),
                when: t(
                  'baris itu diketuk di Pengaturan (hanya di Android)',
                  'that row is tapped in Settings (only on Android)',
                ),
                what: t('tidak ada data lain', 'no other data'),
                to: 'solatify.my.id',
              ),
              leaves(
                Icons.ios_share_outlined,
                t('Berbagi dan file cadangan', 'Sharing and backup file'),
                when: t(
                  'ayat, doa, atau progres dibagikan, atau data dicadangkan ke '
                      'file',
                  'a verse, dua or progress is shared, or data is backed up to '
                      'a file',
                ),
                what: t(
                  'teks yang dibagikan, atau file berisi pengaturan, lokasi, '
                      'penanda, dan semua catatan ibadah',
                  'the text that is shared, or a file with the settings, '
                      'location, bookmarks and all worship records',
                ),
                to: t(
                  'aplikasi yang dipilih saat berbagi',
                  'the app chosen when sharing',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
