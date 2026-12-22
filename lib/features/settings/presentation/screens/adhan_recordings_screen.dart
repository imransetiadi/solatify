import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_screen_scaffold.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';

/// Whose voice calls the adhan and where the recordings come from. The
/// licence of the one for Fajr (CC BY 4.0) asks for the name, the source, the
/// licence and what was changed; the same is in `docs/adhan-recordings.md`.
class AdhanRecordingsScreen extends StatelessWidget {
  const AdhanRecordingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    String t(String id, String en) => l.isEnglish ? en : id;

    Widget row(IconData icon, String title, String text) => SettingsTile(
      icon: icon,
      title: title,
      value: text,
      valueMaxLines: null,
    );

    return SolatifyScreenScaffold(
      title: l.adhanRecordingsTitle,
      backRoute: AppRoutes.settings,
      padding: EdgeInsets.zero,
      child: ListView(
        padding: ResponsiveLayout.pagePadding(context).copyWith(
          top: ResponsiveLayout.itemGap,
          bottom: ResponsiveLayout.bottomSafeGap,
        ),
        children: [
          SettingsSectionHeader(
            title: t('ADZAN SUBUH', 'ADHAN FOR FAJR'),
            icon: Icons.wb_twilight_rounded,
            description: t(
              'Dengan "Ash-shalatu khairum minan naum" dua kali.',
              'With "As-salatu khayrun minan-nawm" twice.',
            ),
          ),
          const SizedBox(height: ResponsiveLayout.itemGap),
          SettingsGroup(
            children: [
              row(
                Icons.record_voice_over_outlined,
                'Ahmed Khalaf',
                t(
                  'Rekamannya sendiri, dari aplikasi Athan '
                      '(github.com/nandxorandor/Athan).',
                  'Own recording, from the app Athan '
                      '(github.com/nandxorandor/Athan).',
                ),
              ),
              row(
                Icons.copyright_rounded,
                t('Lisensi CC BY 4.0', 'Licence CC BY 4.0'),
                t(
                  'creativecommons.org/licenses/by/4.0\n'
                      'Yang diubah: suaranya dikeraskan, desis dikurangi, '
                      'serta jeda kosong di awal dan akhir dipotong.',
                  'creativecommons.org/licenses/by/4.0\n'
                      'Changes: made louder, less hiss, and the silence at '
                      'the beginning and the end cut.',
                ),
              ),
            ],
          ),
          const SizedBox(height: ResponsiveLayout.sectionGap),
          SettingsSectionHeader(
            title: t('ADZAN SALAT LAIN', 'ADHAN FOR THE OTHER PRAYERS'),
            icon: Icons.schedule_rounded,
          ),
          const SizedBox(height: ResponsiveLayout.itemGap),
          SettingsGroup(
            children: [row(Icons.public_rounded, 'IslamCan', 'islamcan.com')],
          ),
          const SizedBox(height: SolatifySpacing.lg),
        ],
      ),
    );
  }
}
