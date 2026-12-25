import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/decimal_text.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/qibla/domain/entities/qibla_place.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_heading_provider.dart';
import 'package:solatify/features/qibla/presentation/providers/qibla_place_provider.dart';
import 'package:solatify/features/qibla/presentation/providers/sun_position_provider.dart';
import 'package:solatify/features/qibla/presentation/widgets/qibla_without_compass.dart';

/// Location access as seen by the Qibla screen. Qibla is computed from the
/// saved location, so missing access only degrades accuracy (shown as a hint).
enum _LocationAccess {
  unknown,
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

const _tabularFigures = [FontFeature.tabularFigures()];

class QiblaScreen extends ConsumerStatefulWidget {
  const QiblaScreen({super.key});

  @override
  ConsumerState<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends ConsumerState<QiblaScreen>
    with WidgetsBindingObserver {
  /// Enter alignment within this offset, leave it only beyond [_exitTolerance]
  /// (hysteresis) so the status does not flicker around the threshold.
  static const double _enterTolerance = 2.0;
  static const double _exitTolerance = 4.0;
  static const Duration _sensorTimeout = Duration(seconds: 4);
  static const Duration _hapticDebounce = Duration(milliseconds: 1500);
  static const Duration _announceThrottle = Duration(seconds: 2);

  bool _isAligned = false;

  /// What the person chose to point a phone without a compass at. Null until
  /// they choose: then the sun is used whenever it can be.
  QiblaReference? _chosenReference;
  bool _sensorTimedOut = false;
  bool _isRequestingAccess = false;
  Timer? _sensorTimer;
  DateTime? _lastHapticAt;
  DateTime? _lastAnnouncedAt;
  String _announcedLabel = '';
  bool _announcedAligned = false;
  double _dialTurns = 0;
  double _needleTurns = 0;
  _LocationAccess _locationAccess = _LocationAccess.unknown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keeps the page from flipping while someone turns around with a flat
    // phone. Android ignores this in split screen and on large screens, so
    // the heading there follows the rotation of the screen. On iOS it is
    // still measured against the portrait top edge.
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    _sensorTimer = Timer(_sensorTimeout, () {
      if (!mounted) return;
      setState(() => _sensorTimedOut = true);
    });
    _checkLocationAccess();
  }

  @override
  void dispose() {
    _sensorTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    // Back to the orientations allowed by Info.plist / the manifest.
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLocationAccess();
      ref.read(qiblaPlaceProvider.notifier).refresh();
    }
  }

  Future<void> _checkLocationAccess() async {
    try {
      final serviceEnabled = await LocationService.isLocationServiceEnabled();
      final permission = await LocationService.checkPermission();
      if (!mounted) return;
      setState(() {
        _locationAccess = !serviceEnabled
            ? _LocationAccess.serviceDisabled
            : switch (permission) {
                LocationPermission.denied => _LocationAccess.denied,
                LocationPermission.deniedForever =>
                  _LocationAccess.deniedForever,
                LocationPermission.unableToDetermine => _LocationAccess.unknown,
                _ => _LocationAccess.granted,
              };
      });
    } catch (error) {
      // Plugin unavailable (tests/desktop): keep using the saved location.
      debugPrint('Qibla location access check skipped: $error');
    }
  }

  Future<void> _resolveLocationAccess() async {
    if (_isRequestingAccess) return;
    setState(() => _isRequestingAccess = true);
    try {
      switch (_locationAccess) {
        case _LocationAccess.serviceDisabled:
          await Geolocator.openLocationSettings();
        case _LocationAccess.deniedForever:
          await Geolocator.openAppSettings();
        case _LocationAccess.denied:
          final permission = await LocationService.requestPermission();
          if (permission == LocationPermission.always ||
              permission == LocationPermission.whileInUse) {
            await ref.read(locationProvider.notifier).updateLocationWithGPS();
            if (mounted) await ref.read(qiblaPlaceProvider.notifier).refresh();
          }
        case _LocationAccess.unknown:
        case _LocationAccess.granted:
          break;
      }
    } catch (error) {
      debugPrint('Qibla location access action failed: $error');
    } finally {
      if (mounted) setState(() => _isRequestingAccess = false);
      await _checkLocationAccess();
    }
  }

  /// Returns a continuous turn value closest to [current] so implicit
  /// rotation never spins the long way round when crossing 0°/360°.
  double _nextTurns(double current, double targetDegrees) {
    final target = targetDegrees / 360;
    var delta = (target - current) % 1.0;
    if (delta > 0.5) delta -= 1.0;
    return current + delta;
  }

  void _updateAlignment(double offsetAbs) {
    final aligned = _isAligned
        ? offsetAbs <= _exitTolerance
        : offsetAbs <= _enterTolerance;
    if (aligned && !_isAligned) {
      final now = DateTime.now();
      final last = _lastHapticAt;
      if (last == null || now.difference(last) >= _hapticDebounce) {
        _lastHapticAt = now;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => SolatifyHaptics.success(),
        );
      }
    }
    _isAligned = aligned;
  }

  /// Screen-reader text for the compass. Updated at most every
  /// [_announceThrottle] (or immediately when alignment flips) so the live
  /// region does not spam announcements on every sensor tick.
  String _spokenLabel({
    required AppLocalizations l,
    required double heading,
    required double offsetSigned,
  }) {
    final now = DateTime.now();
    final last = _lastAnnouncedAt;
    final alignmentChanged = _announcedAligned != _isAligned;
    final throttled = last != null && now.difference(last) < _announceThrottle;
    if (_announcedLabel.isNotEmpty && !alignmentChanged && throttled) {
      return _announcedLabel;
    }

    final headingText = heading.round() % 360;
    final roundedOffset = (offsetSigned.abs() / 5).round() * 5;
    final String label;
    if (_isAligned) {
      label = l.isEnglish
          ? 'Facing Qibla. Phone heading $headingText degrees.'
          : 'Menghadap Kiblat. Arah HP $headingText derajat.';
    } else {
      final right = offsetSigned >= 0;
      label = l.isEnglish
          ? 'Turn about $roundedOffset degrees ${right ? 'right' : 'left'} '
                'to face Qibla. Phone heading $headingText degrees.'
          : 'Putar sekitar $roundedOffset derajat ke '
                '${right ? 'kanan' : 'kiri'} menuju Kiblat. '
                'Arah HP $headingText derajat.';
    }

    if (label != _announcedLabel || alignmentChanged) {
      _announcedLabel = label;
      _announcedAligned = _isAligned;
      _lastAnnouncedAt = now;
    }
    return _announcedLabel;
  }

  /// Screen-reader text for the fixed dial shown without a compass.
  String _fixedDialLabel(
    AppLocalizations l, {
    required double qiblaAngle,
    required double offsetSigned,
    required QiblaReference reference,
  }) {
    final degrees = qiblaAngle.round() % 360;
    final point = compassPointName(qiblaAngle, isEnglish: l.isEnglish);
    final bearing = l.isEnglish
        ? 'Qibla is $degrees degrees clockwise from North, towards the $point.'
        : 'Kiblat $degrees derajat searah jarum jam dari Utara, ke arah '
              '$point.';
    if (reference == QiblaReference.north) {
      return l.isEnglish
          ? '$bearing With the top of the phone pointing North, the needle '
                'points to the Qibla.'
          : '$bearing Bila sisi atas HP menghadap Utara, jarum menunjuk ke '
                'kiblat.';
    }
    final offset = offsetSigned.abs().round();
    final right = offsetSigned >= 0;
    return l.isEnglish
        ? '$bearing Facing the sun, that is $offset degrees to your '
              '${right ? 'right' : 'left'}.'
        : '$bearing Bila menghadap matahari, itu $offset derajat ke '
              '${right ? 'kananmu' : 'kirimu'}.';
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final location = ref.watch(locationProvider);
    final place = ref.watch(qiblaPlaceProvider);
    final qiblaAngle = QiblaPlace.directionFrom(
      place.latitude,
      place.longitude,
    );

    final headingState = ref.watch(qiblaHeadingProvider);
    final sensorHeading = headingState.valueOrNull?.degrees;
    final needsCalibration =
        headingState.valueOrNull?.needsCalibration ?? false;
    final hasSensor = sensorHeading != null;
    final sensorUnavailable =
        !hasSensor &&
        (headingState.hasError || headingState.hasValue || _sensorTimedOut);
    final isCompassLoading = !hasSensor && !sensorUnavailable;
    // Without a compass the phone's direction is unknown: the dial shows how
    // things lie once the person has pointed the top edge North or at the
    // sun, and the screen never says which way to turn.
    final sun = hasSensor || isCompassLoading
        ? null
        : ref.watch(sunPositionProvider);
    final canUseSun = sun != null && sun.isUsableForDirection;
    final reference = canUseSun
        ? _chosenReference ?? QiblaReference.sun
        : QiblaReference.north;
    final heading =
        sensorHeading ??
        (canUseSun && reference == QiblaReference.sun ? sun.azimuth : 0.0);

    // Qibla direction relative to the top of the phone
    // (Bearing to Mecca - Phone's Heading)
    final qiblaRelativeAngle = (qiblaAngle - heading + 360) % 360;
    // Signed offset: positive = turn right (clockwise), negative = turn left.
    final offsetSigned = qiblaRelativeAngle <= 180
        ? qiblaRelativeAngle
        : qiblaRelativeAngle - 360;

    if (!isCompassLoading) {
      if (hasSensor && place.hasDirection) {
        _updateAlignment(offsetSigned.abs());
      } else {
        _isAligned = false;
      }
      _dialTurns = _nextTurns(_dialTurns, -heading);
      _needleTurns = _nextTurns(_needleTurns, qiblaRelativeAngle);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l.isEnglish ? 'Qibla Direction' : 'Arah Kiblat'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
      body: IslamicBackground(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: ResponsiveLayout.pagePadding(context).copyWith(
            top: SolatifySpacing.lg,
            bottom: SolatifySpacing.bottomNav,
          ),
          child: ResponsiveCenter(
            child: Column(
              children: [
                if (place.hasDirection)
                  _LocationCard(
                    place: place.status == QiblaPlaceStatus.measured
                        ? l.qiblaFromHere
                        : location.label,
                    qiblaAngle: qiblaAngle,
                    isEnglish: l.isEnglish,
                    onMeasureAgain: place.status == QiblaPlaceStatus.measured
                        ? _measureAgain
                        : null,
                  )
                else
                  _buildMissingPosition(l, place, location.city),
                if (place.status == QiblaPlaceStatus.savedElsewhere) ...[
                  const SizedBox(height: SolatifySpacing.md),
                  _buildElsewhere(l, location.city),
                ] else if (place.hasDirection &&
                    _locationAccessNeedsAttention) ...[
                  const SizedBox(height: SolatifySpacing.md),
                  _buildLocationAccessState(l, location.city),
                ],
                SizedBox(
                  height: hasSensor || isCompassLoading
                      ? SolatifySpacing.xl
                      : SolatifySpacing.sm,
                ),
                if (!place.hasDirection)
                  const SizedBox.shrink()
                else if (isCompassLoading)
                  SolatifyStateView.loading(
                    compact: true,
                    title: l.isEnglish
                        ? 'Preparing compass'
                        : 'Menyiapkan kompas',
                    description: l.isEnglish
                        ? 'Hold your phone flat while the sensor starts.'
                        : 'Pegang HP mendatar sementara sensor dimulai.',
                  )
                else ...[
                  if (!hasSensor) ...[
                    QiblaNoCompassNotice(
                      canUseSun: canUseSun,
                      isEnglish: l.isEnglish,
                    ),
                    const SizedBox(height: SolatifySpacing.md),
                  ],
                  if (hasSensor && needsCalibration) ...[
                    SolatifyStateView(
                      variant: SolatifyStateVariant.empty,
                      compact: true,
                      icon: Icons.screen_rotation_alt_outlined,
                      title: l.isEnglish
                          ? 'Compass needs calibration'
                          : 'Kompas perlu dikalibrasi',
                      description: l.isEnglish
                          ? 'Move your phone in a figure-eight a few times, '
                                'away from metal and magnets.'
                          : 'Gerakkan HP membentuk angka 8 beberapa kali, '
                                'jauh dari benda logam dan magnet.',
                    ),
                    const SizedBox(height: SolatifySpacing.xl),
                  ],
                  if (hasSensor)
                    _AlignmentStatus(
                      isAligned: _isAligned,
                      offsetSigned: offsetSigned,
                      isEnglish: l.isEnglish,
                    )
                  else ...[
                    if (canUseSun) ...[
                      QiblaReferenceSwitch(
                        selected: reference,
                        onChanged: (value) =>
                            setState(() => _chosenReference = value),
                        isEnglish: l.isEnglish,
                      ),
                      const SizedBox(height: SolatifySpacing.sm),
                    ],
                    QiblaReferenceLabel(
                      reference: reference,
                      isEnglish: l.isEnglish,
                    ),
                  ],
                  SizedBox(
                    height: hasSensor
                        ? SolatifySpacing.xxl
                        : SolatifySpacing.md,
                  ),
                  Semantics(
                    container: true,
                    liveRegion: hasSensor,
                    label: hasSensor
                        ? _spokenLabel(
                            l: l,
                            heading: heading,
                            offsetSigned: offsetSigned,
                          )
                        : _fixedDialLabel(
                            l,
                            qiblaAngle: qiblaAngle,
                            offsetSigned: offsetSigned,
                            reference: reference,
                          ),
                    child: ExcludeSemantics(
                      child: _Compass(
                        dialTurns: _dialTurns,
                        needleTurns: _needleTurns,
                        isAligned: _isAligned,
                        isEnglish: l.isEnglish,
                      ),
                    ),
                  ),
                  const SizedBox(height: SolatifySpacing.xl),
                  _HeadingReadout(
                    heading: sensorHeading,
                    qiblaAngle: qiblaAngle,
                    isEnglish: l.isEnglish,
                  ),
                  const SizedBox(height: SolatifySpacing.lg),
                  if (hasSensor) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: SolatifySpacing.sm,
                      ),
                      child: Text(
                        l.isEnglish
                            ? 'Hold your phone flat. Turn until the Kaaba '
                                  'needle points straight up, ahead of you.'
                            : 'Posisikan HP mendatar. Putar hingga '
                                  'jarum berlambang Kabah lurus tegak ke '
                                  'arah depanmu.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: SolatifyColors.muted(context),
                          fontSize: SolatifyType.caption + 1,
                          height: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: SolatifySpacing.lg),
                    _CalibrationHint(isEnglish: l.isEnglish),
                  ] else
                    QiblaWithoutCompassSteps(
                      reference: reference,
                      isEnglish: l.isEnglish,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get _locationAccessNeedsAttention =>
      _locationAccess == _LocationAccess.denied ||
      _locationAccess == _LocationAccess.deniedForever ||
      _locationAccess == _LocationAccess.serviceDisabled;

  void _measureAgain() {
    SolatifyHaptics.selection();
    ref.read(qiblaPlaceProvider.notifier).measureAgain();
  }

  /// Above the needle for the saved place, when the phone seems to have left it.
  Widget _buildElsewhere(AppLocalizations l, String city) {
    final reason = '${l.qiblaPhoneIsElsewhere(city)} ${l.qiblaHoldsFor(city)}';
    if (_locationAccessNeedsAttention) {
      return _buildLocationAccessState(l, city, description: reason);
    }
    return SolatifyStateView.error(
      compact: true,
      icon: Icons.location_searching_rounded,
      title: l.qiblaPositionNotFound,
      description: reason,
      actionLabel: l.qiblaMeasureAgain,
      onAction: _measureAgain,
    );
  }

  /// In place of the needle, while any direction would be a guess.
  Widget _buildMissingPosition(
    AppLocalizations l,
    QiblaPlace place,
    String city,
  ) {
    final reason = place.isNearKaaba
        ? l.qiblaDiffersNearKaaba
        : l.qiblaPhoneIsElsewhere(city);
    switch (place.status) {
      case QiblaPlaceStatus.saved:
      case QiblaPlaceStatus.savedElsewhere:
      case QiblaPlaceStatus.measured:
        return const SizedBox.shrink();
      case QiblaPlaceStatus.measuring:
        return SolatifyStateView.loading(
          compact: true,
          icon: Icons.my_location_rounded,
          title: l.qiblaFindingPosition,
          description: reason,
        );
      case QiblaPlaceStatus.notFound when _locationAccessNeedsAttention:
        return _buildLocationAccessState(
          l,
          city,
          description: '$reason ${l.qiblaNeedsPosition}',
        );
      case QiblaPlaceStatus.notFound:
      case QiblaPlaceStatus.rough:
        return SolatifyStateView.error(
          compact: true,
          icon: Icons.location_searching_rounded,
          title: place.status == QiblaPlaceStatus.rough
              ? l.qiblaPositionRough
              : l.qiblaPositionNotFound,
          description: '$reason ${l.qiblaTryOutside}',
          actionLabel: l.qiblaMeasureAgain,
          onAction: _measureAgain,
        );
      case QiblaPlaceStatus.approximateOnly:
        return SolatifyStateView.permission(
          compact: true,
          icon: Icons.location_searching_rounded,
          title: l.qiblaPositionRough,
          description: '$reason ${l.qiblaAllowPrecise}',
          actionLabel: l.qiblaOpenPhoneSettings,
          onAction: Geolocator.openAppSettings,
        );
    }
  }

  Widget _buildLocationAccessState(
    AppLocalizations l,
    String city, {
    String? description,
  }) {
    final isEnglish = l.isEnglish;
    final (
      String title,
      String action,
      IconData actionIcon,
    ) = switch (_locationAccess) {
      _LocationAccess.serviceDisabled => (
        isEnglish ? 'Location (GPS) is off' : 'GPS perangkat belum aktif',
        isEnglish ? 'Turn on GPS' : 'Aktifkan GPS',
        Icons.location_on_outlined,
      ),
      _LocationAccess.deniedForever => (
        isEnglish ? 'Location permission blocked' : 'Izin lokasi diblokir',
        isEnglish ? 'Open Settings' : 'Buka Pengaturan',
        Icons.settings_outlined,
      ),
      _ => (
        isEnglish ? 'Location permission needed' : 'Izin lokasi belum aktif',
        isEnglish ? 'Allow location' : 'Izinkan Lokasi',
        Icons.my_location_rounded,
      ),
    };

    return SolatifyStateView.permission(
      compact: true,
      icon: Icons.location_off_outlined,
      title: title,
      description:
          description ??
          (isEnglish
              ? 'Qibla is calculated from your saved location ($city). '
                    'Enable location for a more accurate direction.'
              : 'Kiblat dihitung dari lokasi tersimpan ($city). Aktifkan '
                    'lokasi agar arah lebih akurat.'),
      actionLabel: action,
      actionIcon: actionIcon,
      onAction: _isRequestingAccess ? null : _resolveLocationAccess,
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.place,
    required this.qiblaAngle,
    required this.isEnglish,
    this.onMeasureAgain,
  });

  final String place;
  final double qiblaAngle;
  final bool isEnglish;

  /// For a direction from the position of the phone, which may have moved.
  final VoidCallback? onMeasureAgain;

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.readableAccent(context);
    // Just west of north is 0.0 degrees too, not 360.0.
    final tenths = (qiblaAngle * 10).round() % 3600;
    final bearing = '${oneDecimal(tenths / 10, isEnglish: isEnglish)}°';

    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: SolatifySpacing.compactCard,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              label: isEnglish
                  ? 'Location $place. Qibla $bearing from North.'
                  : 'Lokasi $place. Kiblat $bearing dari Utara.',
              child: ExcludeSemantics(
                child: Row(
                  children: [
                    Container(
                      width: SolatifyIconSize.cardBox,
                      height: SolatifyIconSize.cardBox,
                      decoration: BoxDecoration(
                        color: SolatifyColors.accentSoft(context),
                        borderRadius: SolatifyRadius.icon,
                      ),
                      child: Icon(
                        Icons.my_location,
                        color: accent,
                        size: SolatifyIconSize.cardIcon,
                      ),
                    ),
                    const SizedBox(width: SolatifySpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: SolatifyType.cardTitle,
                              color: SolatifyColors.text(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEnglish
                                ? 'Qibla: $bearing from North'
                                : 'Kiblat: $bearing dari Utara',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: SolatifyColors.muted(context),
                              fontWeight: FontWeight.w600,
                              fontSize: SolatifyType.caption,
                              fontFeatures: _tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (onMeasureAgain != null)
            IconButton(
              onPressed: onMeasureAgain,
              tooltip: AppLocalizations.of(context).qiblaMeasureAgain,
              color: accent,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
    );
  }
}

class _AlignmentStatus extends StatelessWidget {
  const _AlignmentStatus({
    required this.isAligned,
    required this.offsetSigned,
    required this.isEnglish,
  });

  final bool isAligned;
  final double offsetSigned;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final success = SolatifyColors.success(context);
    final textColor = SolatifyColors.text(context);
    final offset = offsetSigned.abs().round();
    final turnRight = offsetSigned >= 0;

    final label = isAligned
        ? (isEnglish ? 'Facing Qibla ✓' : 'Menghadap Kiblat ✓')
        : isEnglish
        ? 'Turn $offset° ${turnRight ? 'right' : 'left'}'
        : 'Putar $offset° ke ${turnRight ? 'kanan' : 'kiri'}';
    final icon = isAligned
        ? Icons.check_circle_rounded
        : turnRight
        ? Icons.rotate_right_rounded
        : Icons.rotate_left_rounded;
    final foreground = isAligned ? success : textColor;

    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: SolatifyMotion.of(context, SolatifyMotion.medium),
        curve: SolatifyMotion.curve,
        constraints: const BoxConstraints(minHeight: SolatifyTapTarget.min),
        padding: const EdgeInsets.symmetric(
          vertical: SolatifySpacing.sm,
          horizontal: SolatifySpacing.xl,
        ),
        decoration: BoxDecoration(
          color: isAligned
              ? success.withValues(alpha: 0.14)
              : SolatifyColors.softSurface(context).withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(SolatifyRadius.lg),
          border: Border.all(
            color: isAligned ? success : SolatifyColors.border(context),
            width: isAligned ? 2 : 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: foreground, size: SolatifyIconSize.cardIcon),
            const SizedBox(width: SolatifySpacing.xs),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                  fontSize: SolatifyType.sectionTitle,
                  fontFeatures: _tabularFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Compass extends StatelessWidget {
  const _Compass({
    required this.dialTurns,
    required this.needleTurns,
    required this.isAligned,
    required this.isEnglish,
  });

  final double dialTurns;
  final double needleTurns;
  final bool isAligned;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final rotationDuration = SolatifyMotion.of(context, SolatifyMotion.fast);
    final success = SolatifyColors.success(context);
    final ringColor = isAligned
        ? success
        : SolatifyColors.borderStrong(context);
    final hubColor = isAligned ? success : SolatifyColors.accent(context);

    // Layers of their own: the needle turns on nearly every frame, and nothing
    // but its angle and that of the dial changes then. (With a LayoutBuilder
    // here, each of those frames would lay out the whole page again.)
    return CustomSingleChildLayout(
      delegate: const _CompassSize(),
      child: RepaintBoundary(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Dial face so ticks/labels stay readable on any background.
            AnimatedContainer(
              duration: SolatifyMotion.of(context, SolatifyMotion.medium),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: SolatifyColors.softSurface(
                  context,
                ).withValues(alpha: 0.92),
                border: Border.all(
                  color: ringColor,
                  width: isAligned ? 3 : 1.5,
                ),
              ),
            ),
            // Rotate the dial according to the compass heading
            AnimatedRotation(
              turns: dialTurns,
              duration: rotationDuration,
              curve: Curves.easeOut,
              child: RepaintBoundary(
                child: CompassDialPaint(isEnglish: isEnglish),
              ),
            ),
            // Rotate the pointing Qibla needle relative to top
            AnimatedRotation(
              turns: needleTurns,
              duration: rotationDuration,
              curve: Curves.easeOut,
              child: RepaintBoundary(
                child: QiblaNeedlePaint(isAligned: isAligned),
              ),
            ),
            // Center hub
            Center(
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hubColor,
                  border: Border.all(
                    color: SolatifyColors.softSurface(context),
                    width: 2.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A square that grows with the width of the page.
class _CompassSize extends SingleChildLayoutDelegate {
  const _CompassSize();

  @override
  Size getSize(BoxConstraints constraints) =>
      Size.square((constraints.maxWidth * 0.82).clamp(200.0, 340.0));

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(getSize(constraints));

  @override
  bool shouldRelayout(_CompassSize oldDelegate) => false;
}

class _HeadingReadout extends StatelessWidget {
  const _HeadingReadout({
    required this.heading,
    required this.qiblaAngle,
    required this.isEnglish,
  });

  /// Where the phone points, or null when there is no compass.
  final double? heading;
  final double qiblaAngle;
  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final heading = this.heading;
    return ExcludeSemantics(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: SolatifySpacing.sm,
        runSpacing: SolatifySpacing.sm,
        children: [
          if (heading != null)
            _ReadoutTile(
              label: isEnglish ? 'Phone' : 'Arah HP',
              value: '${heading.round() % 360}°',
            ),
          _ReadoutTile(
            label: isEnglish ? 'Qibla' : 'Kiblat',
            value: '${qiblaAngle.round() % 360}°',
          ),
          if (heading == null)
            _ReadoutTile(
              label: isEnglish ? 'Direction' : 'Arah',
              value: compassPointName(qiblaAngle, isEnglish: isEnglish),
            ),
        ],
      ),
    );
  }
}

class _ReadoutTile extends StatelessWidget {
  const _ReadoutTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 112),
      padding: const EdgeInsets.symmetric(
        horizontal: SolatifySpacing.md,
        vertical: SolatifySpacing.xs,
      ),
      decoration: BoxDecoration(
        color: SolatifyColors.raisedSurface(context),
        borderRadius: SolatifyRadius.icon,
        border: Border.all(color: SolatifyColors.border(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: SolatifyColors.muted(context),
              fontSize: SolatifyType.eyebrow,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: SolatifyColors.text(context),
              fontSize: SolatifyType.heroTitle,
              fontWeight: FontWeight.w800,
              fontFeatures: _tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalibrationHint extends StatelessWidget {
  const _CalibrationHint({required this.isEnglish});

  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final warning = SolatifyColors.warning(context);
    return GlassContainer(
      borderRadius: SolatifyRadius.md,
      padding: SolatifySpacing.compactCard,
      child: Semantics(
        container: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: SolatifyIconSize.cardBox,
              height: SolatifyIconSize.cardBox,
              decoration: BoxDecoration(
                color: warning.withValues(alpha: 0.14),
                borderRadius: SolatifyRadius.icon,
              ),
              child: Icon(
                Icons.all_inclusive_rounded,
                color: warning,
                size: SolatifyIconSize.cardIcon,
              ),
            ),
            const SizedBox(width: SolatifySpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish
                        ? 'Direction unstable? Calibrate'
                        : 'Arah tidak stabil? Kalibrasi',
                    style: TextStyle(
                      color: SolatifyColors.text(context),
                      fontWeight: FontWeight.w800,
                      fontSize: SolatifyType.body,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isEnglish
                        ? 'Move your phone in a figure-8 a few times and keep '
                              'it away from magnets, metal and electronics.'
                        : 'Gerakkan HP membentuk angka 8 beberapa kali dan '
                              'jauhkan dari magnet, logam, serta perangkat '
                              'elektronik.',
                    style: TextStyle(
                      color: SolatifyColors.muted(context),
                      fontSize: SolatifyType.caption,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Custom Painter for the Compass Card (North, South, East, West indices)
class CompassDialPaint extends StatelessWidget {
  const CompassDialPaint({super.key, this.isEnglish = false});

  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _CompassDialPainter(
        tickColor: SolatifyColors.muted(context).withValues(alpha: 0.55),
        majorTickColor: SolatifyColors.text(context),
        northColor: SolatifyColors.accent(context),
        labelColor: SolatifyColors.muted(context),
        // Indonesian labels: Utara, Timur, Selatan, Barat
        labels: isEnglish
            ? const ['N', 'E', 'S', 'W']
            : const ['U', 'T', 'S', 'B'],
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  _CompassDialPainter({
    required this.tickColor,
    required this.majorTickColor,
    required this.northColor,
    required this.labelColor,
    required this.labels,
  });

  final Color tickColor;
  final Color majorTickColor;
  final Color northColor;
  final Color labelColor;
  final List<String> labels;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    final tickPaint = Paint()
      ..color = tickColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final majorTickPaint = Paint()
      ..color = majorTickColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Draw compass degree ticks
    for (int i = 0; i < 360; i += 10) {
      final angle = i * pi / 180;
      final isMajor = i % 90 == 0;
      final isMedium = i % 30 == 0 && !isMajor;
      final length = isMajor
          ? 12
          : isMedium
          ? 8
          : 4;

      final startOffset = Offset(
        center.dx + (radius - length) * sin(angle),
        center.dy - (radius - length) * cos(angle),
      );
      final endOffset = Offset(
        center.dx + radius * sin(angle),
        center.dy - radius * cos(angle),
      );

      canvas.drawLine(
        startOffset,
        endOffset,
        isMajor ? majorTickPaint : tickPaint,
      );
    }

    // Draw cardinal letters (N/U, E/T, S, W/B)
    for (var index = 0; index < 4; index++) {
      final angle = index * 90 * pi / 180;
      final isNorth = index == 0;

      textPainter.text = TextSpan(
        text: labels[index],
        style: TextStyle(
          color: isNorth ? northColor : labelColor,
          fontSize: isNorth ? 18 : 16,
          fontWeight: isNorth ? FontWeight.w900 : FontWeight.bold,
        ),
      );
      textPainter.layout();

      final offset = Offset(
        center.dx + (radius - 28) * sin(angle) - textPainter.width / 2,
        center.dy - (radius - 28) * cos(angle) - textPainter.height / 2,
      );

      textPainter.paint(canvas, offset);
    }
  }

  @override
  bool shouldRepaint(covariant _CompassDialPainter oldDelegate) =>
      oldDelegate.tickColor != tickColor ||
      oldDelegate.majorTickColor != majorTickColor ||
      oldDelegate.northColor != northColor ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.labels != labels;
}

// Custom Painter for the pointing Qibla needle (arrow pointed up)
class QiblaNeedlePaint extends StatelessWidget {
  const QiblaNeedlePaint({super.key, this.isAligned = false});

  final bool isAligned;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _QiblaNeedlePainter(
        color: isAligned
            ? SolatifyColors.success(context)
            : SolatifyColors.text(context),
      ),
    );
  }
}

class _QiblaNeedlePainter extends CustomPainter {
  _QiblaNeedlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final needlePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Draw arrow path (pointing straight up on the canvas)
    final path = Path();
    path.moveTo(center.dx, center.dy - radius + 15); // Top Tip
    path.lineTo(center.dx - 12, center.dy - radius + 55); // Bottom Left
    path.lineTo(center.dx - 4, center.dy - radius + 48); // Notch Left
    path.lineTo(center.dx - 4, center.dy); // Shaft bottom left
    path.lineTo(center.dx + 4, center.dy); // Shaft bottom right
    path.lineTo(center.dx + 4, center.dy - radius + 48); // Notch Right
    path.lineTo(center.dx + 12, center.dy - radius + 55); // Bottom Right
    path.close();

    canvas.drawPath(path, needlePaint);

    // Draw a small Kaaba icon at the tip
    final iconPainter = TextPainter(textDirection: TextDirection.ltr);
    iconPainter.text = const TextSpan(
      text: '🕋',
      style: TextStyle(fontSize: 20),
    );
    iconPainter.layout();

    final iconOffset = Offset(
      center.dx - iconPainter.width / 2,
      center.dy - radius - 8,
    );
    iconPainter.paint(canvas, iconOffset);
  }

  @override
  bool shouldRepaint(covariant _QiblaNeedlePainter oldDelegate) =>
      oldDelegate.color != color;
}
