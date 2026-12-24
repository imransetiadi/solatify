import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/decimal_text.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/core/utils/sign_in_page.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/mosque/data/mosque_local_data_source.dart';
import 'package:solatify/features/mosque/data/mosque_remote_data_source.dart';
import 'package:solatify/features/mosque/data/mosque_search_utils.dart';
import 'package:solatify/features/mosque/presentation/widgets/mosque_area_map.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Why the GPS position could not be used (presentation-only state).
enum _LocationIssue { none, serviceDisabled, denied, deniedForever }

const _tabularFigures = [FontFeature.tabularFigures()];

class NearbyMosqueScreen extends ConsumerStatefulWidget {
  const NearbyMosqueScreen({super.key});

  @override
  ConsumerState<NearbyMosqueScreen> createState() => _NearbyMosqueScreenState();
}

class _NearbyMosqueScreenState extends ConsumerState<NearbyMosqueScreen>
    with WidgetsBindingObserver {
  static const _searchRadiusMeters = MosqueRemoteDataSource.searchRadiusMeters;

  /// The first server answers in about a second; slow ones may need half a
  /// minute.
  static const _longSearch = Duration(seconds: 6);

  /// Copy is built when a message is set, in the current app language.
  String _t(String id, String en) =>
      mounted && AppLocalizations.of(context).isEnglish ? en : id;

  String get _serverBusyMessage => _t(
    'Server peta sedang sibuk atau koneksimu lambat. Coba lagi beberapa saat lagi.',
    'The map server is busy or your connection is slow. Please try again shortly.',
  );
  String get _offlineMessage => _t(
    'Tidak ada koneksi internet. Periksa koneksi lalu coba lagi.',
    'No internet connection. Check your connection and try again.',
  );
  String get _signInMessage => _t(
    'Wi-Fi ini mungkin memintamu masuk dulu. Buka browser, selesaikan proses masuk, lalu coba lagi.',
    'This Wi-Fi may ask you to sign in first. Open your browser, sign in, then try again.',
  );
  String get _searchFailedMessage => _t(
    'Terjadi kendala saat mencari masjid terdekat. Silakan coba lagi.',
    'Something went wrong while searching for nearby mosques. Please try again.',
  );

  String _messageFor(Object error) {
    if (_isOffline(error)) return _offlineMessage;
    if (needsWifiSignIn(error)) return _signInMessage;
    return _isNetworkError(error) ? _serverBusyMessage : _searchFailedMessage;
  }

  /// No connection at all, as opposed to a slow or overloaded server.
  bool _isOffline(Object error) =>
      error is SocketException ||
      (error is http.ClientException &&
          error.message.toLowerCase().contains('host lookup'));
  static final Map<String, List<MosqueItem>> _mosqueMemoryCache = {};

  final MosqueLocalDataSource _localDataSource = const MosqueLocalDataSource();
  final MosqueRemoteDataSource _remoteDataSource = MosqueRemoteDataSource();

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final GlobalKey _searchFieldKey = GlobalKey();
  List<MosqueItem> _mosques = const [];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  /// Null until the first lookup starts; shown as "Preparing location".
  String? _locationStatusMessage;
  _LocationIssue _locationIssue = _LocationIssue.none;
  double? _gpsLatitude;
  double? _gpsLongitude;
  String? _origin;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNearbyMosques());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// The keyboard opened.
  @override
  void didChangeMetrics() => _scrollToResults();

  /// The field is halfway down the page. Moved to the top while someone
  /// types, the mosques found are between it and the keyboard.
  void _scrollToResults() {
    if (!_searchFocusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final field = _searchFieldKey.currentContext;
      if (field != null && field.mounted) Scrollable.ensureVisible(field);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _locationIssue != _LocationIssue.none &&
        !_isLoading) {
      _retryIfAccessChanged();
    }
  }

  /// Back from the phone's settings, or from anything else: searches again
  /// only when something was changed there.
  Future<void> _retryIfAccessChanged() async {
    try {
      final issue = _issueFor(
        await LocationService.isLocationServiceEnabled(),
        await LocationService.checkPermission(),
      );
      if (!mounted || _isLoading || issue == _locationIssue) return;
      await _loadNearbyMosques();
    } catch (error) {
      debugPrint('Mosque location access check skipped: $error');
    }
  }

  _LocationIssue _issueFor(bool serviceEnabled, LocationPermission permission) {
    if (!serviceEnabled) return _LocationIssue.serviceDisabled;
    return switch (permission) {
      LocationPermission.deniedForever => _LocationIssue.deniedForever,
      // Android tells a refusal for good only in answer to the question.
      LocationPermission.denied =>
        _locationIssue == _LocationIssue.deniedForever
            ? _LocationIssue.deniedForever
            : _LocationIssue.denied,
      _ => _LocationIssue.none,
    };
  }

  /// The phone's question for the location comes by itself only the first
  /// time. After a refusal it takes a button, which passes [ask].
  Future<void> _loadNearbyMosques({bool ask = false}) async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _locationStatusMessage = _t(
        'Mengecek GPS perangkat...',
        'Checking device GPS...',
      );
    });

    try {
      final serviceEnabled = await LocationService.isLocationServiceEnabled();
      var permission = await LocationService.checkPermission();
      if (serviceEnabled &&
          permission == LocationPermission.denied &&
          (ask || !LocationService.permissionAsked)) {
        permission = await LocationService.requestPermission();
      }
      final position = await LocationService.getCurrentPosition().timeout(
        const Duration(seconds: 12),
        onTimeout: () => null,
      );
      if (!mounted) return;

      final location = ref.read(locationProvider);
      final latitude = position?.latitude ?? location.latitude;
      final longitude = position?.longitude ?? location.longitude;
      final cacheKey = buildMosqueCacheKey(
        latitude: latitude,
        longitude: longitude,
        radiusMeters: _searchRadiusMeters,
      );

      // The GPS position is only used for this search. It used to replace
      // the saved location too, silently changing the prayer-times city,
      // the Qibla and the notification schedule of users who picked a city
      // by hand.

      final locationStatusMessage = position != null
          ? _t(
              'Menggunakan lokasi GPS saat ini.',
              'Using your current GPS location.',
            )
          : _buildFallbackLocationMessage(serviceEnabled, permission);
      final locationIssue = position != null
          ? _LocationIssue.none
          : _issueFor(serviceEnabled, permission);
      // A saved city is not a GPS position, so it gets its name.
      final origin = position != null
          ? 'GPS: ${latitude.toStringAsFixed(4)}, '
                '${longitude.toStringAsFixed(4)}'
          : location.label;

      final cachedMosques =
          _mosqueMemoryCache[cacheKey] ??
          await _localDataSource.loadLastResultNear(
            latitude: latitude,
            longitude: longitude,
          );
      if (!mounted) return;
      setState(() {
        _gpsLatitude = latitude;
        _gpsLongitude = longitude;
        _origin = origin;
        _locationStatusMessage = [
          locationStatusMessage,
          cachedMosques != null
              ? _t('Memuat pembaruan...', 'Loading updates...')
              : _t('Mencari masjid...', 'Searching for mosques...'),
        ].join(' ');
        _locationIssue = locationIssue;
        if (cachedMosques != null) _mosques = cachedMosques;
      });

      final longSearch = Timer(_longSearch, () {
        if (!mounted) return;
        setState(
          () => _locationStatusMessage = [
            locationStatusMessage,
            _t(
              'Lebih lama dari biasanya, masih mencari...',
              'Taking longer than usual, still searching...',
            ),
          ].join(' '),
        );
      });
      final List<MosqueItem> mosques;
      try {
        mosques = await _remoteDataSource.searchNearby(
          latitude: latitude,
          longitude: longitude,
        );
      } catch (error) {
        debugPrint('Nearby mosque search failed: $error');
        if (!mounted) return;
        setState(() {
          _gpsLatitude = latitude;
          _gpsLongitude = longitude;
          _origin = origin;
          _locationStatusMessage = locationStatusMessage;
          _locationIssue = locationIssue;
          _isLoading = false;
          _hasLoaded = true;
          // Cached results (if any) stay visible; the banner explains why.
          _errorMessage = _messageFor(error);
        });
        return;
      } finally {
        longSearch.cancel();
      }

      // An overloaded server can answer "no results" for an area that has
      // mosques. Keep known results instead of replacing them with nothing.
      final keepCached =
          mosques.isEmpty && cachedMosques != null && cachedMosques.isNotEmpty;
      if (mosques.isNotEmpty) {
        _mosqueMemoryCache[cacheKey] = mosques;
        await _localDataSource.saveLastResult(
          latitude: latitude,
          longitude: longitude,
          mosques: mosques,
        );
      }

      if (!mounted) return;

      setState(() {
        _gpsLatitude = latitude;
        _gpsLongitude = longitude;
        _origin = origin;
        _locationStatusMessage = locationStatusMessage;
        _locationIssue = locationIssue;
        _mosques = keepCached ? cachedMosques : mosques;
        _isLoading = false;
        _hasLoaded = true;
        // A genuinely empty result is rendered as an empty state, not an
        // error.
        _errorMessage = keepCached ? _serverBusyMessage : null;
      });
    } catch (error) {
      debugPrint('Nearby mosque search failed: $error');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasLoaded = true;
        _errorMessage = _messageFor(error);
      });
    }
  }

  bool _isNetworkError(Object error) {
    final text = error.toString().toLowerCase();
    return error is TimeoutException ||
        text.contains('socket') ||
        text.contains('timeout') ||
        text.contains('connection') ||
        text.contains('overpass');
  }

  Future<void> _resolveLocationIssue() async {
    try {
      switch (_locationIssue) {
        case _LocationIssue.serviceDisabled:
          await Geolocator.openLocationSettings();
          return; // Reloaded on app resume.
        case _LocationIssue.deniedForever:
          await Geolocator.openAppSettings();
          return; // Reloaded on app resume.
        case _LocationIssue.denied:
        case _LocationIssue.none:
          break;
      }
    } catch (error) {
      debugPrint('Mosque location access action failed: $error');
    }
    await _loadNearbyMosques(ask: true);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  List<MosqueItem> get _filteredMosques {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _mosques;
    return _mosques
        .where(
          (mosque) =>
              mosque.name.toLowerCase().contains(query) ||
              mosque.address.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  String _buildFallbackLocationMessage(
    bool serviceEnabled,
    LocationPermission permission,
  ) {
    if (!serviceEnabled) {
      return _t(
        'GPS perangkat belum aktif. Menggunakan lokasi tersimpan.',
        'Device GPS is off. Using your saved location.',
      );
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return _t(
        'Izin lokasi belum aktif. Menggunakan lokasi tersimpan.',
        'Location permission is off. Using your saved location.',
      );
    }

    return _t(
      'GPS belum mendapatkan posisi. Menggunakan lokasi tersimpan.',
      'GPS has no position yet. Using your saved location.',
    );
  }

  Future<void> _launchMapUri(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;

      debugPrint('Map launch returned false for $uri');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Tidak dapat membuka aplikasi peta.',
              'Could not open a maps app.',
            ),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error launching map URL $uri: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Tidak dapat membuka aplikasi peta.',
              'Could not open a maps app.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openInMap(MosqueItem mosque) async {
    final uri = buildMosqueMapUri(
      latitude: mosque.latitude,
      longitude: mosque.longitude,
      platform: _currentMapPlatform(),
    );
    await _launchMapUri(uri);
  }

  Future<void> _openRoute(MosqueItem mosque) async {
    final uri = buildMosqueRouteUri(
      latitude: mosque.latitude,
      longitude: mosque.longitude,
      platform: _currentMapPlatform(),
    );
    await _launchMapUri(uri);
  }

  MosqueMapPlatform _currentMapPlatform() {
    return defaultTargetPlatform == TargetPlatform.iOS
        ? MosqueMapPlatform.ios
        : MosqueMapPlatform.android;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isEnglish = l.isEnglish;
    final theme = Theme.of(context);
    final primaryColor = AppTheme.readableAccent(context);
    final textColor = SolatifyColors.text(context);
    final mutedColor = SolatifyColors.muted(context);
    final filtered = _filteredMosques;
    final showSkeleton = !_hasLoaded || (_isLoading && _mosques.isEmpty);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: textColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        title: Text(
          isEnglish ? 'Nearby Mosques' : 'Masjid Terdekat',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: IslamicBackground(
        child: ResponsiveCenter(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: ResponsiveLayout.pagePadding(
                  context,
                ).copyWith(top: SolatifySpacing.lg, bottom: 0),
                sliver: SliverList.list(
                  children: [
                    _buildHeader(
                      isEnglish,
                      primaryColor,
                      textColor,
                      mutedColor,
                    ),
                    if (_locationIssue != _LocationIssue.none) ...[
                      const SizedBox(height: SolatifySpacing.md),
                      _buildLocationIssueState(isEnglish),
                    ],
                    const SizedBox(height: SolatifySpacing.lg),
                    MosqueAreaMapCard(
                      latitude: _gpsLatitude,
                      longitude: _gpsLongitude,
                      mosques: _mosques,
                      primary: primaryColor,
                      textColor: textColor,
                      mutedColor: mutedColor,
                      isEnglish: isEnglish,
                    ),
                    const SizedBox(height: SolatifySpacing.lg),
                    if (_mosques.isNotEmpty) ...[
                      _buildSearchField(isEnglish),
                      const SizedBox(height: SolatifySpacing.sm),
                      _buildResultSummary(
                        isEnglish,
                        filtered.length,
                        mutedColor,
                      ),
                      const SizedBox(height: SolatifySpacing.sm),
                    ],
                    AnimatedSwitcher(
                      transitionBuilder: SolatifyMotion.fade,
                      duration: SolatifyMotion.of(context, SolatifyMotion.fast),
                      child: _isLoading && _mosques.isNotEmpty
                          ? Padding(
                              padding: const EdgeInsets.only(
                                bottom: SolatifySpacing.sm,
                              ),
                              child: Semantics(
                                label: isEnglish
                                    ? 'Updating mosque list'
                                    : 'Memperbarui daftar masjid',
                                child: LinearProgressIndicator(
                                  minHeight: 2,
                                  color: primaryColor,
                                  backgroundColor: primaryColor.withValues(
                                    alpha: 0.12,
                                  ),
                                ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    // Not between the field and what someone looks for.
                    if (_errorMessage != null &&
                        _mosques.isNotEmpty &&
                        _query.trim().isEmpty) ...[
                      SolatifyStateView.error(
                        compact: true,
                        title: isEnglish
                            ? 'Could not refresh'
                            : 'Pembaruan belum berhasil',
                        description: isEnglish
                            ? '${_errorMessage!} Showing the last results.'
                            : '${_errorMessage!} Menampilkan hasil terakhir.',
                        actionLabel: isEnglish ? 'Try Again' : 'Coba Lagi',
                        onAction: _loadNearbyMosques,
                      ),
                      const SizedBox(height: SolatifySpacing.md),
                    ],
                  ],
                ),
              ),
              SliverPadding(
                padding: ResponsiveLayout.pagePadding(
                  context,
                ).copyWith(top: 0, bottom: SolatifySpacing.bottomNav),
                sliver: showSkeleton
                    ? _MosqueSkeletonList(isEnglish: isEnglish)
                    : _errorMessage != null && _mosques.isEmpty
                    ? SliverToBoxAdapter(
                        child: SolatifyStateView.error(
                          title: isEnglish
                              ? 'Search did not succeed'
                              : 'Pencarian belum berhasil',
                          description: _errorMessage!,
                          icon: Icons.cloud_off_rounded,
                          actionLabel: isEnglish ? 'Try Again' : 'Coba Lagi',
                          onAction: _loadNearbyMosques,
                        ),
                      )
                    : _mosques.isEmpty
                    ? SliverToBoxAdapter(
                        child: SolatifyStateView.empty(
                          title: isEnglish
                              ? 'No mosques found'
                              : 'Belum ada masjid ditemukan',
                          description: isEnglish
                              ? 'No mosques found on OpenStreetMap within ${_searchRadiusMeters ~/ 1000} km.'
                              : 'Tidak ada masjid yang ditemukan di OpenStreetMap dalam radius ${_searchRadiusMeters ~/ 1000} km.',
                          icon: Icons.mosque_outlined,
                          actionLabel: isEnglish ? 'Search Again' : 'Cari Lagi',
                          onAction: _loadNearbyMosques,
                        ),
                      )
                    : filtered.isEmpty
                    ? SliverToBoxAdapter(
                        child: SolatifyStateView.empty(
                          title: isEnglish
                              ? 'No matching mosques'
                              : 'Tidak ada masjid yang cocok',
                          description: isEnglish
                              ? 'Nothing matches "${_query.trim()}". Try another name or street.'
                              : 'Tidak ada hasil untuk "${_query.trim()}". Coba nama atau jalan lain.',
                          icon: Icons.search_off_rounded,
                          actionLabel: isEnglish
                              ? 'Clear search'
                              : 'Hapus pencarian',
                          actionIcon: Icons.close_rounded,
                          onAction: _clearSearch,
                        ),
                      )
                    : SliverList.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final mosque = filtered[index];
                          return _MosqueCard(
                            key: ValueKey(mosque.id),
                            mosque: mosque,
                            primary: primaryColor,
                            textColor: textColor,
                            mutedColor: mutedColor,
                            isEnglish: isEnglish,
                            onOpenMap: () => _openInMap(mosque),
                            onOpenRoute: () => _openRoute(mosque),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    bool isEnglish,
    Color primaryColor,
    Color textColor,
    Color mutedColor,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEnglish
                    ? 'Find mosques around you'
                    : 'Temukan masjid terdekat di sekitarmu',
                style: TextStyle(
                  color: textColor,
                  fontSize: SolatifyType.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Semantics(
                liveRegion: true,
                child: Text(
                  _locationStatusMessage ??
                      _t('Menyiapkan lokasi...', 'Preparing location...'),
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: SolatifyType.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_origin case final origin?) ...[
                const SizedBox(height: 2),
                Text(
                  origin,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: SolatifyType.eyebrow,
                    fontWeight: FontWeight.w600,
                    fontFeatures: _tabularFigures,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: SolatifySpacing.xs),
        IconButton(
          icon: const Icon(Icons.my_location),
          color: primaryColor,
          constraints: const BoxConstraints(
            minWidth: SolatifyTapTarget.min,
            minHeight: SolatifyTapTarget.min,
          ),
          tooltip: isEnglish
              ? 'Use current GPS location'
              : 'Gunakan Lokasi GPS Saat Ini',
          onPressed: _isLoading
              ? null
              : () {
                  SolatifyHaptics.selection();
                  _loadNearbyMosques(ask: true);
                },
        ),
      ],
    );
  }

  Widget _buildLocationIssueState(bool isEnglish) {
    final (String title, String action) = switch (_locationIssue) {
      _LocationIssue.serviceDisabled => (
        isEnglish ? 'Location (GPS) is off' : 'GPS perangkat belum aktif',
        isEnglish ? 'Turn on GPS' : 'Aktifkan GPS',
      ),
      _LocationIssue.deniedForever => (
        isEnglish ? 'Location permission blocked' : 'Izin lokasi diblokir',
        isEnglish ? 'Open Settings' : 'Buka Pengaturan',
      ),
      _ => (
        isEnglish ? 'Location permission needed' : 'Izin lokasi belum aktif',
        isEnglish ? 'Allow location' : 'Izinkan Lokasi',
      ),
    };

    return SolatifyStateView.permission(
      compact: true,
      icon: Icons.location_off_outlined,
      title: title,
      description: isEnglish
          ? 'Results use your saved location, so distances may be off.'
          : 'Hasil memakai lokasi tersimpan, jadi jarak bisa kurang akurat.',
      actionLabel: action,
      actionIcon: _locationIssue == _LocationIssue.denied
          ? Icons.my_location_rounded
          : null,
      onAction: _isLoading ? null : _resolveLocationIssue,
    );
  }

  Widget _buildSearchField(bool isEnglish) {
    return TextField(
      key: _searchFieldKey,
      controller: _searchController,
      focusNode: _searchFocusNode,
      textInputAction: TextInputAction.search,
      onChanged: (value) {
        setState(() => _query = value);
        _scrollToResults();
      },
      decoration: InputDecoration(
        hintText: isEnglish
            ? 'Search mosque name or address'
            : 'Cari nama masjid atau alamat',
        hintMaxLines: 2,
        // What is typed takes one line, level with the icon.
        maintainHintSize: false,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: isEnglish ? 'Clear search' : 'Hapus pencarian',
                onPressed: _clearSearch,
              ),
      ),
    );
  }

  Widget _buildResultSummary(bool isEnglish, int shown, Color mutedColor) {
    final total = _mosques.length;
    final radiusKm = _searchRadiusMeters ~/ 1000;
    final text = _query.trim().isEmpty
        ? (isEnglish
              ? '$total mosques within $radiusKm km · nearest first'
              : '$total masjid dalam $radiusKm km · terdekat dulu')
        : (isEnglish
              ? '$shown of $total mosques'
              : '$shown dari $total masjid');
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: TextStyle(
          color: mutedColor,
          fontSize: SolatifyType.caption,
          fontWeight: FontWeight.w700,
          fontFeatures: _tabularFigures,
        ),
      ),
    );
  }
}

String _formatDistance(double meters, {required bool isEnglish}) {
  final km = meters / 1000;
  return km < 1
      ? '${meters.round()} m'
      : '${oneDecimal(km, isEnglish: isEnglish)} km';
}

class _MosqueCard extends StatelessWidget {
  const _MosqueCard({
    super.key,
    required this.mosque,
    required this.primary,
    required this.textColor,
    required this.mutedColor,
    required this.isEnglish,
    required this.onOpenMap,
    required this.onOpenRoute,
  });

  final MosqueItem mosque;
  final Color primary;
  final Color textColor;
  final Color mutedColor;
  final bool isEnglish;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final distanceLabel = _formatDistance(
      mosque.distanceInMeters,
      isEnglish: isEnglish,
    );
    final name = displayMosqueName(mosque.name, isEnglish: isEnglish);
    final address = displayMosqueAddress(mosque.address, isEnglish: isEnglish);
    const buttonPadding = EdgeInsets.symmetric(horizontal: SolatifySpacing.sm);

    return GlassContainer(
      margin: const EdgeInsets.only(bottom: ResponsiveLayout.itemGap),
      borderRadius: SolatifyRadius.lg,
      padding: SolatifySpacing.compactCard,
      onTap: onOpenRoute,
      semanticLabel: isEnglish
          ? '$name, $distanceLabel away'
          : '$name, berjarak $distanceLabel',
      semanticHint: isEnglish ? 'Shows directions' : 'Menampilkan rute',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: SolatifyIconSize.cardBox,
                  height: SolatifyIconSize.cardBox,
                  decoration: BoxDecoration(
                    color: SolatifyColors.accentSoft(context),
                    borderRadius: SolatifyRadius.icon,
                  ),
                  child: Icon(
                    Icons.mosque_outlined,
                    color: primary,
                    size: SolatifyIconSize.cardIcon + 3,
                  ),
                ),
              ),
              const SizedBox(width: SolatifySpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontSize: SolatifyType.cardTitle + 1,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      address,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: SolatifyType.caption + 1,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SolatifySpacing.xs),
              ExcludeSemantics(
                child: _DistancePill(label: distanceLabel, color: primary),
              ),
            ],
          ),
          const SizedBox(height: SolatifySpacing.md),
          Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: isEnglish
                      ? 'Show $name in maps'
                      : 'Lihat $name di peta',
                  excludeFromSemantics: true,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, SolatifyTapTarget.min),
                      padding: buttonPadding,
                    ),
                    onPressed: onOpenMap,
                    icon: const Icon(Icons.map_outlined, size: 17),
                    label: Text(
                      isEnglish ? 'View Map' : 'Lihat Peta',
                      semanticsLabel: isEnglish
                          ? 'View Map: $name'
                          : 'Lihat Peta: $name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: SolatifySpacing.sm),
              Expanded(
                child: Tooltip(
                  message: isEnglish ? 'Directions to $name' : 'Rute ke $name',
                  excludeFromSemantics: true,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, SolatifyTapTarget.min),
                      padding: buttonPadding,
                    ),
                    onPressed: onOpenRoute,
                    icon: const Icon(Icons.navigation_rounded, size: 17),
                    label: Text(
                      isEnglish ? 'Directions' : 'Rute',
                      semanticsLabel: isEnglish
                          ? 'Directions to $name'
                          : 'Rute ke $name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DistancePill extends StatelessWidget {
  const _DistancePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: SolatifyColors.accentSoft(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.near_me_rounded, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: SolatifyType.body,
              fontWeight: FontWeight.w800,
              fontFeatures: _tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

/// Static placeholder cards shown while the first search runs. Kept
/// non-animated so it is calm and never fights reduce-motion settings.
class _MosqueSkeletonList extends StatelessWidget {
  const _MosqueSkeletonList({required this.isEnglish});

  final bool isEnglish;

  @override
  Widget build(BuildContext context) {
    final block = SolatifyColors.raisedSurface(context);

    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: Alignment.centerLeft,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: block,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );

    return SliverToBoxAdapter(
      child: Semantics(
        liveRegion: true,
        label: isEnglish
            ? 'Searching for nearby mosques'
            : 'Mencari masjid terdekat',
        child: ExcludeSemantics(
          child: Column(
            children: List.generate(
              3,
              (_) => GlassContainer(
                margin: const EdgeInsets.only(bottom: ResponsiveLayout.itemGap),
                borderRadius: SolatifyRadius.lg,
                padding: SolatifySpacing.compactCard,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: SolatifyIconSize.cardBox,
                          height: SolatifyIconSize.cardBox,
                          decoration: BoxDecoration(
                            color: block,
                            borderRadius: SolatifyRadius.icon,
                          ),
                        ),
                        const SizedBox(width: SolatifySpacing.sm),
                        Expanded(
                          child: Column(
                            children: [
                              bar(0.7, 14),
                              const SizedBox(height: 8),
                              bar(0.9, 10),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: SolatifySpacing.md),
                    Container(
                      height: SolatifyTapTarget.min,
                      decoration: BoxDecoration(
                        color: block,
                        borderRadius: BorderRadius.circular(SolatifyRadius.sm),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
