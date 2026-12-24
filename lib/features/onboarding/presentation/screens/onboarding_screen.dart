import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/widgets/action_message.dart';
import 'package:solatify/core/widgets/page_title.dart';
import 'package:solatify/core/widgets/solatify_logo.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/onboarding/presentation/widgets/onboarding_step_indicator.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/presentation/asr_question_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/method_choices_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/asr_question_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_choice_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_suggestion_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with RestorationMixin {
  static const int _stepCount = 4;
  static const int _welcomeStep = 0;
  static const int _locationStep = 1;
  static const int _notificationStep = 2;
  static const int _summaryStep = 3;

  late final PageController _pageController;

  /// Kept when Android ends the app in the background: somebody who looked up
  /// their city elsewhere goes on where they were.
  final RestorableInt _step = RestorableInt(_welcomeStep);
  int get _currentPage => _step.value;

  @override
  String get restorationId => 'setup';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_step, 'step');
    if (initialRestore) {
      _pageController = PageController(initialPage: _currentPage);
    }
  }

  /// Set when GPS detection fails (permission denied, service off, timeout)
  /// so the location step can explain the manual fallback inline.
  bool _gpsFailed = false;

  /// The place that the phone found by itself, named on the next step.
  String? _detectedPlace;

  /// True while the OS notification permission prompt is in flight.
  bool _isRequestingNotifications = false;

  /// True while a backup is being chosen and read.
  bool _isRestoring = false;

  @override
  void dispose() {
    _pageController.dispose();
    _step.dispose();
    super.dispose();
  }

  bool get _isEnglish => AppLocalizations.of(context).isEnglish;

  String _t(String id, String en) => _isEnglish ? en : id;

  void _goToPage(int page) {
    if (!_pageController.hasClients) return;
    final duration = SolatifyMotion.of(context, SolatifyMotion.slow);
    if (duration == Duration.zero) {
      _pageController.jumpToPage(page);
    } else {
      _pageController.animateToPage(
        page,
        duration: duration,
        curve: SolatifyMotion.curve,
      );
    }
  }

  void _nextPage() {
    if (_currentPage < _stepCount - 1) {
      _goToPage(_currentPage + 1);
    }
  }

  /// Asks the OS for notification permission (user-initiated, never at app
  /// startup), mirrors the result into settings, then advances. Any platform
  /// failure is logged and the user still continues onboarding.
  Future<void> _requestNotificationPermission() async {
    if (_isRequestingNotifications) return;
    setState(() => _isRequestingNotifications = true);
    try {
      final service = NotificationService();
      await service.requestAndroidPermissions();
      await service.requestIosPermissions();
      final readiness = await service.getReadinessStatus();
      final granted =
          readiness.status == NotificationReadinessStatus.ready ||
          readiness.status == NotificationReadinessStatus.inexactScheduling;
      await ref
          .read(settingsProvider.notifier)
          .applyOnboardingReminderAnswer(granted: granted);
    } catch (e, stack) {
      debugPrint(
        'Onboarding notification permission request failed: $e\n$stack',
      );
    } finally {
      if (mounted) {
        setState(() => _isRequestingNotifications = false);
        _nextPage();
      }
    }
  }

  /// Someone with a backup has gone through these steps before, on another
  /// phone. Only the permission is new here.
  Future<void> _restoreBackup() async {
    setState(() => _isRestoring = true);
    final isRestored = await restoreChosenBackup(context, ref);
    if (!mounted) return;
    setState(() => _isRestoring = false);
    if (!isRestored) return;
    if (!ref.read(settingsProvider).onboardingCompleted) return;
    await allowRestoredAdhan(ref);
    if (mounted) context.go(AppRoutes.home);
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _goToPage(_currentPage - 1);
    }
  }

  Future<void> _showManualCityDialog() async {
    final city = await showManualLocationDialog(context);
    if (city == null || !mounted) return;
    setState(() {
      _gpsFailed = false;
      _detectedPlace = null;
    });
    _nextPage();
  }

  Future<void> _detectLocationAutomatically() async {
    final page = _currentPage;
    final success = await ref
        .read(locationProvider.notifier)
        .updateLocationWithGPS();
    // Someone who chose a city instead of waiting has moved on already.
    if (!mounted || _currentPage != page) return;
    if (success) {
      setState(() {
        _gpsFailed = false;
        _detectedPlace = ref.read(locationProvider).label;
      });
      _nextPage();
    } else {
      setState(() => _gpsFailed = true);
      // The provider's errorMessage is a raw, Indonesian-only exception
      // string; show a localised message instead.
      showActionMessage(
        context,
        message: _t(
          'Lokasi tidak dapat dideteksi. Pastikan GPS aktif, atau pilih kota secara manual.',
          'Your location could not be detected. Turn on GPS or choose a city manually.',
        ),
        duration: const Duration(seconds: 6),
        actionLabel: _t('Pilih Manual', 'Choose Manually'),
        onAction: () {
          if (mounted) _showManualCityDialog();
        },
      );
    }
  }

  Future<void> _finishOnboarding() async {
    try {
      await ref.read(settingsProvider.notifier).completeOnboarding();
    } catch (e) {
      // Without this the button silently did nothing when saving failed.
      debugPrint('Completing onboarding failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _t(
                'Pengaturan belum tersimpan. Silakan coba lagi.',
                'Your settings could not be saved. Please try again.',
              ),
            ),
          ),
        );
      return;
    }
    if (mounted) {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(locationProvider);
    final isShort = MediaQuery.sizeOf(context).height < 700;

    return PopScope(
      canPop: _currentPage == _welcomeStep,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _prevPage();
      },
      child: Scaffold(
        body: IslamicBackground(
          child: SafeArea(
            child: ResponsiveCenter(
              maxWidth: 600,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final pinActions = _hasRoomForActions(constraints.maxHeight);
                  return Column(
                    children: [
                      _buildHeader(isShort),
                      Expanded(
                        child: PageView(
                          controller: _pageController,
                          onPageChanged: (page) {
                            setState(() {
                              _step.value = page;
                            });
                          },
                          children: [
                            _buildWelcomeSlide(isShort, pinActions),
                            _buildLocationSlide(location, isShort, pinActions),
                            _buildNotificationSlide(isShort, pinActions),
                            _buildSummarySlide(location, isShort),
                          ],
                        ),
                      ),
                      _buildFooter(location, pinActions),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whether the actions of a step can stand still below its card, so that
  /// they stay in sight when large text makes the card scroll. In a very low
  /// window (split screen) they scroll with the card instead.
  bool _hasRoomForActions(double height) =>
      height >= 300 + MediaQuery.textScalerOf(context).scale(160);

  Widget? _stepActions(int step, LocationEntity location) => switch (step) {
    _welcomeStep => _buildWelcomeActions(),
    _locationStep => _buildLocationActions(location),
    _notificationStep => _buildNotificationAction(),
    _ => null,
  };

  Widget _buildHeader(bool isShort) {
    return PageTitle(
      child: Semantics(
        label: 'Solatify',
        excludeSemantics: true,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: isShort ? SolatifySpacing.sm : SolatifySpacing.xl,
            horizontal: SolatifySpacing.lg,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SolatifyLogo(size: 32),
              const SizedBox(width: SolatifySpacing.sm),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'SOLATIFY',
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(LocationEntity location, bool pinActions) {
    final padding = ResponsiveLayout.pagePadding(context);
    final showBack = _currentPage > _welcomeStep;
    final actions = pinActions ? _stepActions(_currentPage, location) : null;

    final Widget primary;
    switch (_currentPage) {
      case _locationStep:
      case _notificationStep:
        // The step has its own primary action; this is only a way to move on
        // without granting anything.
        primary = Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: _nextPage,
            child: Text(
              _currentPage == _notificationStep
                  ? _t('Lewati dahulu', 'Skip for now')
                  : _t('Lewati', 'Skip'),
            ),
          ),
        );
      case _summaryStep:
        primary = FilledButton(
          onPressed: _finishOnboarding,
          child: Text(
            _t('Masuk ke Beranda', 'Go to Home'),
            textAlign: TextAlign.center,
          ),
        );
      default:
        primary = FilledButton(
          onPressed: _nextPage,
          child: Text(_t('LANJUT', 'NEXT'), textAlign: TextAlign.center),
        );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left,
        SolatifySpacing.xs,
        padding.right,
        SolatifySpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OnboardingStepIndicator(
            currentStep: _currentPage,
            stepCount: _stepCount,
          ),
          const SizedBox(height: SolatifySpacing.md),
          if (actions != null) ...[
            actions,
            const SizedBox(height: SolatifySpacing.sm),
          ],
          Row(
            children: [
              if (showBack) ...[
                TextButton.icon(
                  onPressed: _prevPage,
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: Text(AppLocalizations.of(context).back),
                ),
                const SizedBox(width: SolatifySpacing.sm),
              ],
              Expanded(child: primary),
            ],
          ),
        ],
      ),
    );
  }

  Widget _slideCard({required List<Widget> children}) {
    return GlassContainer(
      opacity: 0.92,
      borderRadius: SolatifyRadius.lg,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: SolatifySpacing.xl,
        vertical: SolatifySpacing.xxl - 2,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _slideIcon(IconData icon, bool isShort, {Color? color}) {
    final size = isShort ? 64.0 : 84.0;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: SolatifyColors.accentSoft(context),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: size * 0.5,
          color: color ?? SolatifyColors.accent(context),
        ),
      ),
    );
  }

  Widget _slideTitle(String text) {
    return Semantics(
      header: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: SolatifyColors.text(context),
          fontSize: 22,
          fontWeight: FontWeight.bold,
          height: 1.25,
        ),
      ),
    );
  }

  Widget _slideBody(String text) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: SolatifyColors.muted(context),
        fontSize: 15,
        height: 1.5,
      ),
    );
  }

  Widget _buildWelcomeSlide(bool isShort, bool pinActions) {
    return OnboardingSlideFrame(
      padding: _slidePadding(),
      child: _slideCard(
        children: [
          SolatifyLogo(size: isShort ? 72 : 96),
          SizedBox(height: isShort ? SolatifySpacing.lg : SolatifySpacing.xxl),
          _slideTitle(_t('Selamat Datang', 'Welcome')),
          const SizedBox(height: SolatifySpacing.md),
          _slideBody(
            _t(
              "Solatify membantumu mengelola jadwal salat, membaca Al-Qur'an, mencari kiblat, dan menemukan masjid terdekat.",
              "Solatify helps you keep prayer times, read the Qur'an, find the qibla, and discover nearby mosques.",
            ),
          ),
          const SizedBox(height: SolatifySpacing.lg),
          _slideBody(
            _t(
              'Hanya butuh 1 menit untuk menyiapkannya.',
              'Setup takes about a minute.',
            ),
          ),
          if (!pinActions) ...[
            const SizedBox(height: SolatifySpacing.lg),
            _buildWelcomeActions(),
          ],
        ],
      ),
    );
  }

  Widget _buildWelcomeActions() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _buildLanguageSwitch(),
      const SizedBox(height: SolatifySpacing.xs),
      TextButton.icon(
        onPressed: _isRestoring ? null : _restoreBackup,
        icon: const Icon(Icons.settings_backup_restore_rounded, size: 18),
        label: Text(
          _t('Pulihkan dari cadangan', 'Restore from a backup'),
          textAlign: TextAlign.center,
        ),
      ),
    ],
  );

  /// Each language is written in itself, so it can be found from the other.
  Widget _buildLanguageSwitch() {
    final l = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: l.chooseLanguage,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, SolatifyTapTarget.min)),
        ),
        segments: const [
          ButtonSegment(value: 'id', label: Text('Indonesia')),
          ButtonSegment(value: 'en', label: Text('English')),
        ],
        selected: {ref.watch(settingsProvider).language},
        onSelectionChanged: (selection) =>
            ref.read(settingsProvider.notifier).updateLanguage(selection.first),
      ),
    );
  }

  Widget _buildLocationSlide(
    LocationEntity location,
    bool isShort,
    bool pinActions,
  ) {
    final hasCity = location.city.trim().isNotEmpty;
    return OnboardingSlideFrame(
      padding: _slidePadding(),
      child: _slideCard(
        children: [
          _slideIcon(Icons.location_on_outlined, isShort),
          SizedBox(height: isShort ? SolatifySpacing.lg : SolatifySpacing.xl),
          _slideTitle(_t('Atur Lokasimu', 'Set Your Location')),
          const SizedBox(height: SolatifySpacing.sm),
          _slideBody(
            _t(
              'Lokasi dipakai untuk menghitung jadwal salat dan arah kiblat yang akurat di tempatmu.',
              'Your location is used to calculate accurate prayer times and qibla direction where you are.',
            ),
          ),
          const SizedBox(height: SolatifySpacing.md),
          _InfoLine(
            icon: Icons.wifi_off_outlined,
            text: _t(
              'Tidak ingin memakai GPS? Pilih kota secara manual, tetap berfungsi offline.',
              "Prefer not to use GPS? Pick a city manually, it works offline too.",
            ),
          ),
          if (hasCity) ...[
            const SizedBox(height: SolatifySpacing.xs),
            _InfoLine(
              icon: Icons.place_outlined,
              text: location.isAssumed
                  ? _t(
                      'Selama belum dipilih, jadwalnya untuk ${location.label}.',
                      'Until you choose, the times are for ${location.label}.',
                    )
                  : _t(
                      'Lokasi saat ini: ${location.label}',
                      'Current location: ${location.label}',
                    ),
            ),
          ],
          if (_gpsFailed && !location.isLoading) ...[
            const SizedBox(height: SolatifySpacing.md),
            _NoticeBox(
              text: _t(
                'Lokasi tidak dapat dideteksi. Periksa izin lokasi atau GPS, atau pilih kota manual untuk melanjutkan.',
                'Location could not be detected. Check location permission or GPS, or choose a city manually to continue.',
              ),
            ),
          ],
          if (!pinActions) ...[
            const SizedBox(height: SolatifySpacing.xl),
            _buildLocationActions(location),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationActions(LocationEntity location) {
    if (location.isLoading) {
      return Semantics(
        liveRegion: true,
        label: _t('Mendeteksi lokasi…', 'Detecting location…'),
        child: ExcludeSemantics(
          child: Column(
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: SolatifySpacing.sm),
              Text(
                _t('Mendeteksi lokasi…', 'Detecting location…'),
                style: TextStyle(color: SolatifyColors.muted(context)),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _detectLocationAutomatically,
          icon: const Icon(Icons.my_location),
          label: Text(
            _gpsFailed
                ? _t('Coba Deteksi Lagi', 'Try Detecting Again')
                : _t(
                    'Deteksi Lokasi Otomatis (GPS)',
                    'Detect Location Automatically (GPS)',
                  ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: SolatifySpacing.sm),
        OutlinedButton.icon(
          onPressed: _showManualCityDialog,
          icon: const Icon(Icons.map_outlined),
          label: Text(
            _t('Pilih Kota Manual (Offline)', 'Choose City Manually (Offline)'),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationSlide(bool isShort, bool pinActions) {
    final place = _detectedPlace;
    return OnboardingSlideFrame(
      padding: _slidePadding(),
      child: _slideCard(
        children: [
          // In the page and not as a message, which would lie on the buttons.
          if (place != null) ...[
            Semantics(
              liveRegion: true,
              child: _InfoLine(
                icon: Icons.place_outlined,
                text: _t(
                  'Lokasi terdeteksi: $place',
                  'Location detected: $place',
                ),
              ),
            ),
            const SizedBox(height: SolatifySpacing.md),
          ],
          _slideIcon(Icons.notifications_active_outlined, isShort),
          SizedBox(height: isShort ? SolatifySpacing.lg : SolatifySpacing.xl),
          _slideTitle(_t('Aktifkan Pengingat', 'Turn On Reminders')),
          const SizedBox(height: SolatifySpacing.sm),
          _slideBody(
            _t(
              'Dapatkan pengingat saat waktu salat tiba agar ibadah tidak terlewat.',
              'Get a reminder when each prayer time begins so you never miss it.',
            ),
          ),
          const SizedBox(height: SolatifySpacing.md),
          // Nobody should be surprised by it in the middle of a meeting.
          if (ref.watch(settingsProvider).notificationSoundMode == 'adhan') ...[
            _InfoLine(
              icon: Icons.volume_up_outlined,
              text: _t(
                'Adzan berbunyi di HP ini setiap kali waktu salat tiba.',
                'The adhan sounds on this phone whenever a prayer time begins.',
              ),
            ),
            const SizedBox(height: SolatifySpacing.xs),
          ],
          _InfoLine(
            icon: Icons.tune,
            text: _t(
              'Bunyinya dapat diganti, dan pengingat tiap salat dapat dimatikan, kapan saja di Pengaturan.',
              'You can change the sound, or turn off the reminder of any prayer, anytime in Settings.',
            ),
          ),
          if (!pinActions) ...[
            const SizedBox(height: SolatifySpacing.xl),
            _buildNotificationAction(),
          ],
        ],
      ),
    );
  }

  Widget _buildNotificationAction() {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: _isRequestingNotifications
            ? null
            : _requestNotificationPermission,
        icon: _isRequestingNotifications
            ? const SizedBox.square(
                dimension: SolatifyIconSize.inline,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.check_circle_outline),
        label: Text(
          _t('Izinkan Notifikasi', 'Allow Notifications'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildSummarySlide(LocationEntity location, bool isShort) {
    final l = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final method = settings.calculationMethod;
    final suggested = MethodSuggestionCard.pendingFor(
      settings,
      location.country,
    );
    final choices = ref.watch(methodChoicesProvider(ref.watch(todayProvider)));
    final asr = ref.watch(asrQuestionProvider(ref.watch(todayProvider)));
    return OnboardingSlideFrame(
      padding: _slidePadding(),
      child: _slideCard(
        children: [
          _slideIcon(
            Icons.check_circle_outline,
            isShort,
            color: SolatifyColors.success(context),
          ),
          SizedBox(height: isShort ? SolatifySpacing.lg : SolatifySpacing.xl),
          _slideTitle(
            _t('Solatify Siap Digunakan!', 'Solatify Is Ready to Use!'),
          ),
          const SizedBox(height: SolatifySpacing.xl),
          // Before the list: below it nobody would see it on a small phone.
          if (choices != null) ...[
            MethodChoiceCard(choices: choices),
            const SizedBox(height: SolatifySpacing.md),
          ],
          if (suggested != null) ...[
            MethodSuggestionCard(country: location.country, method: suggested),
            const SizedBox(height: SolatifySpacing.md),
          ] else if (asr != null) ...[
            AsrQuestionCard(times: asr),
            const SizedBox(height: SolatifySpacing.md),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(SolatifySpacing.lg),
            decoration: BoxDecoration(
              color: SolatifyColors.raisedSurface(context),
              borderRadius: SolatifyRadius.compactCard,
              border: Border.all(color: SolatifyColors.border(context)),
            ),
            child: Column(
              children: [
                _buildSummaryRow(
                  _t('Kota Aktif', 'Active City'),
                  location.label,
                  SolatifyColors.text(context),
                ),
                const Divider(height: SolatifySpacing.xl),
                _buildSummaryRow(
                  _t('Koordinat', 'Coordinates'),
                  '${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}',
                  SolatifyColors.muted(context),
                ),
                const Divider(height: SolatifySpacing.xl),
                _buildSummaryRow(
                  AppLocalizations.of(context).calculationMethod,
                  calculationMethodLabels[method] ?? method,
                  SolatifyColors.accent(context),
                ),
                const Divider(height: SolatifySpacing.xl),
                if (settings.asrMadhabChosen) ...[
                  _buildSummaryRow(
                    l.asrMadhab,
                    l.asrMadhabLabel(settings.asrMadhab),
                    SolatifyColors.text(context),
                  ),
                  const Divider(height: SolatifySpacing.xl),
                ],
                _buildSummaryRow(
                  _t('Pengingat Salat', 'Prayer Reminders'),
                  !settings.adhanNotificationsEnabled
                      ? _t('Mati', 'Off')
                      : settings.notificationSoundMode == 'adhan'
                      ? _t('Aktif, dengan adzan', 'On, with the adhan')
                      : _t('Aktif', 'On'),
                  SolatifyColors.text(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: SolatifySpacing.lg),
          _slideBody(
            _t(
              'Semua ini dapat diubah kapan saja di Pengaturan.',
              'You can change all of this anytime in Settings.',
            ),
          ),
        ],
      ),
    );
  }

  EdgeInsets _slidePadding() {
    final page = ResponsiveLayout.pagePadding(context);
    return EdgeInsets.symmetric(
      horizontal: page.left,
      vertical: SolatifySpacing.xs,
    );
  }

  Widget _buildSummaryRow(String label, String value, Color valueColor) {
    // Stacked label/value so long city names and large text never squeeze.
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: SolatifyColors.muted(context),
              fontSize: SolatifyType.caption,
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: double.infinity,
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor,
                fontWeight: FontWeight.bold,
                fontSize: SolatifyType.body,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = SolatifyColors.muted(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: ExcludeSemantics(
            child: Icon(icon, size: SolatifyIconSize.inline, color: muted),
          ),
        ),
        const SizedBox(width: SolatifySpacing.xs),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: muted,
              fontSize: SolatifyType.caption + 1,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final warning = SolatifyColors.warning(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(SolatifySpacing.md),
        decoration: BoxDecoration(
          color: warning.withValues(alpha: 0.10),
          borderRadius: SolatifyRadius.icon,
          border: Border.all(color: warning.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.info_outline,
                size: SolatifyIconSize.cardIcon,
                color: warning,
              ),
            ),
            const SizedBox(width: SolatifySpacing.sm),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: SolatifyColors.text(context),
                  fontSize: SolatifyType.caption + 1,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
