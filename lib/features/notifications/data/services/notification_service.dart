import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';
import 'package:solatify/features/notifications/domain/entities/notification_history_entry.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_ends_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:timezone/timezone.dart' as tz;

enum NotificationReadinessStatus {
  ready,
  needsNotificationPermission,
  inexactScheduling,
  unknown,
}

class NotificationReadiness {
  const NotificationReadiness({
    required this.status,
    required this.title,
    required this.message,
    required this.needsPermissionAction,
    required this.canSendTestNotification,
  });

  factory NotificationReadiness.ready() {
    return const NotificationReadiness(
      status: NotificationReadinessStatus.ready,
      title: 'Notifikasi aktif',
      message: 'Pengingat waktu salat siap digunakan.',
      needsPermissionAction: false,
      canSendTestNotification: true,
    );
  }

  factory NotificationReadiness.needsNotificationPermission() {
    return const NotificationReadiness(
      status: NotificationReadinessStatus.needsNotificationPermission,
      title: 'Perlu izin notifikasi',
      message: 'Aktifkan izin agar pengingat waktu salat dapat muncul.',
      needsPermissionAction: true,
      canSendTestNotification: false,
    );
  }

  factory NotificationReadiness.inexactScheduling() {
    return const NotificationReadiness(
      status: NotificationReadinessStatus.inexactScheduling,
      title: 'Jadwal mungkin tidak tepat',
      message: 'Aktifkan alarm tepat waktu agar pengingat lebih akurat.',
      needsPermissionAction: true,
      canSendTestNotification: true,
    );
  }

  factory NotificationReadiness.unknown() {
    return const NotificationReadiness(
      status: NotificationReadinessStatus.unknown,
      title: 'Periksa izin notifikasi',
      message: 'Status notifikasi belum dapat dipastikan.',
      needsPermissionAction: true,
      canSendTestNotification: false,
    );
  }

  final NotificationReadinessStatus status;
  final String title;
  final String message;
  final bool needsPermissionAction;
  final bool canSendTestNotification;
}

/// A prayer that was ticked on its notification, and its day in the tracker.
typedef PrayedTick = ({String prayerKey, DateTime date});

class NotificationService {
  NotificationService._internal();

  factory NotificationService() {
    return _instance;
  }
  static final NotificationService _instance = NotificationService._internal();

  static const String _prayerChannelId = 'prayer_times_adhan_channel';
  static const String _prayerBeepChannelId = 'prayer_times_beep_channel';
  static const String _prayerSilentChannelId = 'prayer_times_silent_channel';
  static const String _diagnosticChannelId = 'solatify_diagnostic_channel_v2';

  /// Marks iOS adhan notifications (adhan sound mode, not reminders) so the
  /// app can play the full adhan when one arrives in the foreground or is
  /// tapped. Must match `adhanThreadIdentifier` in `AppDelegate.swift`.
  static const String iosAdhanThreadIdentifier = 'solatify.adhan';
  static const List<String> _legacyPrayerChannelIds = [
    'prayer_times_adhan_channel_v2',
    'prayer_times_adhan_channel_v7',
  ];
  static const MethodChannel _androidPrayerAlarmChannel = MethodChannel(
    'solatify/android_prayer_alarms',
  );
  static const MethodChannel _iosSettingsChannel = MethodChannel(
    'solatify/ios_settings',
  );

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// The app started without a page from a tapped notification.
  bool _startedWithoutRoute = false;
  bool _canUseExactAlarms = true;

  /// Rings like an alarm clock; see `AdhanPlaybackService.kt`. iOS lets no
  /// notification sound for more than 30 seconds.
  static const String ringSoundMode = 'ring';
  static const int _ringTrialNotificationId = 8005;
  static bool get canRing => defaultTargetPlatform == TargetPlatform.android;

  static String soundModeOf(
    PrayerNotificationRequest request,
    String soundMode,
  ) => request.rings ? ringSoundMode : soundMode;

  /// Lets the suhoor reminder ring now, to hear what it does. Completes when
  /// it has ended or was stopped.
  Future<void> tryRinging({
    required String title,
    required String body,
    required bool isEnglish,
  }) async {
    if (!canRing) return;

    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>(
        'ringNow',
        _androidPrayerAlarm(
          prayerKey: suhoorNotificationKey,
          text: (title: title, body: body),
          scheduledAt: DateTime.now(),
          notificationId: _ringTrialNotificationId,
          isReminder: true,
          soundMode: ringSoundMode,
          language: isEnglish ? 'en' : 'id',
        ),
      );
      await _flutterLocalNotificationsPlugin.cancel(
        id: _ringTrialNotificationId,
      );
    } catch (e) {
      debugPrint('Error trying the ringing: $e');
    }
  }

  Future<void> stopRinging() async {
    if (!canRing) return;

    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>('stopRinging');
    } catch (e) {
      debugPrint('Error stopping the ringing: $e');
    }
  }

  Future<bool> scheduleAndroidPrayerAlarm({
    required String prayerKey,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required int notificationId,
    required bool isReminder,
    required String soundMode,
    String? language,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    try {
      final scheduled = await _androidPrayerAlarmChannel.invokeMethod<bool>(
        'schedulePrayerAlarm',
        _androidPrayerAlarm(
          prayerKey: prayerKey,
          text: (title: title, body: body),
          scheduledAt: scheduledAt,
          notificationId: notificationId,
          isReminder: isReminder,
          soundMode: soundMode,
          language: language,
        ),
      );
      return scheduled ?? false;
    } catch (e, stack) {
      debugPrint('Error scheduling native Android prayer alarm: $e\n$stack');
      return false;
    }
  }

  /// Cancels [cancelIds] and sets the alarms for [requests] in one call, which
  /// Android works through in the background. Returns the requests that still
  /// have to be scheduled one by one: normally none, or null when that goes
  /// for the whole plan, [cancelIds] included, as on iOS.
  Future<List<PrayerNotificationRequest>?> syncAndroidPrayerAlarms({
    required List<int> cancelIds,
    required List<PrayerNotificationRequest> requests,
    required String location,
    required String timezoneName,
    required String soundMode,
    required bool isEnglish,
    required bool uses24Hours,
    required String? Function(PrayerNotificationRequest request) detailOf,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;

    try {
      await _ensureInitialized();
      final alarms = [
        for (final request in requests)
          _androidPrayerAlarm(
            prayerKey: request.prayerKey,
            text: _prayerNotificationText(
              prayerKey: request.prayerKey,
              location: location,
              prayerTime: formatClockTime(
                request.prayerTime,
                uses24Hours: uses24Hours,
              ),
              notificationTime: request.notificationTime,
              timezoneName: timezoneName,
              isEnglish: isEnglish,
              reminderMinutes: request.isReminder
                  ? request.prayerTime
                        .difference(request.notificationTime)
                        .inMinutes
                  : null,
              detail: detailOf(request),
              soundMode: soundMode,
            ),
            scheduledAt: request.notificationTime,
            notificationId: request.notificationId,
            isReminder: request.isReminder,
            soundMode: soundModeOf(request, soundMode),
            language: isEnglish ? 'en' : 'id',
            logDate: request.logDate,
            endsAt: prayerOfEndsKey(request.prayerKey) == null
                ? null
                : request.prayerTime,
          ),
      ];
      final failedIds = await _androidPrayerAlarmChannel
          .invokeMethod<List<dynamic>>('syncPrayerAlarms', {
            'cancelIds': cancelIds,
            'alarms': alarms,
            // For a notice when the phone leaves this time zone.
            'city': _town(location),
            'timezone': timezoneName,
          });
      if (failedIds == null) return null;

      // Left by a time when the native alarms were not available.
      final doneIds = {
        ...cancelIds,
        for (final request in requests) request.notificationId,
      }..removeAll(failedIds);
      for (final pending
          in await _flutterLocalNotificationsPlugin
              .pendingNotificationRequests()) {
        if (doneIds.contains(pending.id)) {
          await _flutterLocalNotificationsPlugin.cancel(id: pending.id);
        }
      }
      return [
        for (final request in requests)
          if (failedIds.contains(request.notificationId)) request,
      ];
    } catch (e, stack) {
      debugPrint('Error syncing native Android prayer alarms: $e\n$stack');
      return null;
    }
  }

  static Map<String, Object?> _androidPrayerAlarm({
    required String prayerKey,
    required ({String title, String body}) text,
    required DateTime scheduledAt,
    required int notificationId,
    required bool isReminder,
    required String soundMode,
    required String? language,
    DateTime? logDate,
    DateTime? endsAt,
  }) => {
    'id': notificationId,
    'prayerKey': prayerKey,
    'title': text.title,
    'body': text.body,
    'scheduledAtMillis': scheduledAt.millisecondsSinceEpoch,
    'isReminder': isReminder,
    'soundMode': soundMode,
    // With a language, title and body are final (localised, reminder copy
    // included) and the native side uses them as they are.
    'language': ?language,
    // Gives the notification its button "Sudah salat".
    if (logDate != null) 'logDate': dayKey(logDate),
    // Then the notification goes away by itself.
    'endsAtMillis': ?endsAt?.millisecondsSinceEpoch,
  };

  /// The prayers ticked with the button "Sudah salat" of a notification that
  /// are not in the tracker yet, oldest first. Android keeps them until
  /// [forgetAndroidPrayedTicks].
  Future<List<PrayedTick>> waitingAndroidPrayedTicks() async {
    if (defaultTargetPlatform != TargetPlatform.android) return const [];

    try {
      final ticks = await _androidPrayerAlarmChannel
          .invokeMethod<List<dynamic>>('waitingPrayed');
      return [
        for (final tick in ticks ?? const [])
          (
            prayerKey: '${(tick as Map)['prayerKey']}',
            date: DateTime.parse('${tick['logDate']}'),
          ),
      ];
    } catch (e) {
      debugPrint('Error reading the ticked prayers: $e');
      return const [];
    }
  }

  /// The [count] oldest ones are in the tracker now.
  Future<void> forgetAndroidPrayedTicks(int count) async {
    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>('forgetPrayed', {
        'count': count,
      });
    } catch (e) {
      debugPrint('Error forgetting the ticked prayers: $e');
    }
  }

  /// Calls [onTick] when a prayer is ticked on its notification while the app
  /// is open.
  void listenForAndroidPrayedTicks(VoidCallback? onTick) {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    _androidPrayerAlarmChannel.setMethodCallHandler(
      onTick == null
          ? null
          : (call) async {
              if (call.method == 'prayed') onTick();
            },
    );
  }

  /// Notifications for prayers up to and including [day] get no button "Sudah
  /// salat"; with null all of them have it.
  Future<void> hideAndroidPrayedButtonThrough(DateTime? day) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>(
        'hidePrayedButtonThrough',
        {'day': day == null ? null : dayKey(day)},
      );
    } catch (e) {
      debugPrint('Error hiding the button on prayer notifications: $e');
    }
  }

  /// Takes away the shown reminders that the time of a prayer is about to end,
  /// [except] those about the given prayers. Returns the IDs that it cancelled
  /// with everything planned under them.
  Future<Set<int>> removePrayerEndsReminders({
    required Set<String> except,
  }) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _androidPrayerAlarmChannel.invokeMethod<void>(
          'removePrayerEndsReminders',
          {
            'except': [for (final prayer in except) prayerEndsKey(prayer)],
          },
        );
        return const {};
      }

      final removedIds = <int>{};
      for (final shown
          in await _flutterLocalNotificationsPlugin.getActiveNotifications()) {
        final prayer = prayerOfEndsKey(shown.payload ?? '');
        final id = shown.id;
        if (prayer == null || id == null || except.contains(prayer)) continue;
        await _flutterLocalNotificationsPlugin.cancel(id: id);
        removedIds.add(id);
      }
      return removedIds;
    } catch (e) {
      debugPrint('Error removing the reminders before a time ends: $e');
      return const {};
    }
  }

  Future<void> cancelAllAndroidPrayerAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>(
        'cancelAllPrayerAlarms',
      );
    } catch (e) {
      debugPrint('Error cancelling native Android prayer alarms: $e');
    }
  }

  Future<void> cancelAndroidPrayerAlarm(int notificationId) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>('cancelPrayerAlarm', {
        'id': notificationId,
      });
    } catch (e) {
      debugPrint('Error cancelling native Android prayer alarm: $e');
    }
  }

  /// False when Android runs the app without its window, for example for a
  /// button of a headset after the app was closed. The native alarms belong to
  /// the window: they cannot be read or changed then, and go on as planned.
  Future<bool> canReachPrayerAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      await _androidPrayerAlarmChannel.invokeMethod<void>(
        'canScheduleExactAlarms',
      );
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return true;
    }
  }

  Future<List<int>> getPendingAndroidPrayerAlarmIds() async {
    if (defaultTargetPlatform != TargetPlatform.android) return const [];

    try {
      final ids = await _androidPrayerAlarmChannel.invokeMethod<List<dynamic>>(
        'getPendingPrayerAlarmIds',
      );
      return ids?.whereType<int>().toList(growable: false) ?? const [];
    } catch (e) {
      debugPrint('Error reading native Android prayer alarm IDs: $e');
      return const [];
    }
  }

  /// What keeps the user from hearing the whole adhan although its alarm and
  /// its notification are allowed; null when nothing does.
  Future<AdhanProblem?> soundProblem() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;

    try {
      return switch (await _androidPrayerAlarmChannel.invokeMethod<String>(
        'adhanProblem',
      )) {
        'totalSilence' => AdhanProblem.totalSilence,
        'alarmVolumeZero' => AdhanProblem.alarmVolumeZero,
        'byNotification' => AdhanProblem.softer,
        'cutShort' => AdhanProblem.cutShort,
        _ => null,
      };
    } catch (e) {
      debugPrint('Error checking the sound of the adhan: $e');
      return null;
    }
  }

  Future<bool> openAndroidSoundSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    try {
      return await _androidPrayerAlarmChannel.invokeMethod<bool>(
            'openSoundSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Error opening Android sound settings: $e');
      return false;
    }
  }

  Future<bool> isIgnoringAndroidBatteryOptimizations() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;

    try {
      return await _androidPrayerAlarmChannel.invokeMethod<bool>(
            'isIgnoringBatteryOptimizations',
          ) ??
          true;
    } catch (e) {
      debugPrint('Error checking Android battery optimization status: $e');
      return true;
    }
  }

  Future<bool> openAndroidBatteryOptimizationSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    try {
      return await _androidPrayerAlarmChannel.invokeMethod<bool>(
            'openBatteryOptimizationSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Error opening Android battery optimization settings: $e');
      return false;
    }
  }

  Future<bool> openAndroidNotificationSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    try {
      return await _androidPrayerAlarmChannel.invokeMethod<bool>(
            'openNotificationSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Error opening Android notification settings: $e');
      return false;
    }
  }

  Future<bool> openIosNotificationSettings() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;

    try {
      return await _iosSettingsChannel.invokeMethod<bool>(
            'openNotificationSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Error opening iOS notification settings: $e');
      return false;
    }
  }

  Future<bool> requestIosPermissions() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return true;

    try {
      await _ensureInitialized();
      final nativeGranted = await _iosSettingsChannel.invokeMethod<bool>(
        'requestNotificationPermissions',
      );
      if (nativeGranted != null) {
        debugPrint(
          'Native iOS notification permission granted: $nativeGranted',
        );
        return nativeGranted;
      }

      final iosImplementation = _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final granted = await iosImplementation?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('iOS notification permission granted: $granted');
      return granted ?? false;
    } catch (e, stack) {
      debugPrint('Error requesting iOS notification permission: $e\n$stack');
      return false;
    }
  }

  Future<bool> openPlatformNotificationSettings() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return openIosNotificationSettings();
    }

    return openAndroidNotificationSettings();
  }

  Future<bool> openAndroidExactAlarmSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;

    try {
      return await _androidPrayerAlarmChannel.invokeMethod<bool>(
            'openExactAlarmSettings',
          ) ??
          false;
    } catch (e) {
      debugPrint('Error opening Android exact alarm settings: $e');
      return false;
    }
  }

  /// The language of the app, for the names that Android shows.
  bool _isEnglish = false;

  /// Names the notification categories in the settings of Android, and the
  /// test notification, in the language of the app.
  Future<void> useLanguage({required bool isEnglish}) async {
    if (_isEnglish == isEnglish) return;
    _isEnglish = isEnglish;
    // Creating a category that exists only renames it: what the user chose
    // for its sound stays.
    if (_initialized) await _createNotificationChannel();
  }

  ({String name, String description}) _category(String channelId) =>
      switch ((channelId, _isEnglish)) {
        (_prayerChannelId, true) => (
          name: 'Prayer times with the adhan',
          description: 'Plays the adhan when a prayer time begins',
        ),
        (_prayerChannelId, false) => (
          name: 'Waktu salat dengan adzan',
          description: 'Memutar adzan saat masuk waktu salat',
        ),
        (_prayerBeepChannelId, true) => (
          name: 'Prayer times and reminders with a short sound',
          description: 'Also the reminders before a prayer',
        ),
        (_prayerBeepChannelId, false) => (
          name: 'Waktu salat dan pengingat dengan bunyi singkat',
          description: 'Termasuk pengingat sebelum waktu salat',
        ),
        (_prayerSilentChannelId, true) => (
          name: 'Prayer times without sound',
          description: 'Shows prayer times and reminders silently',
        ),
        (_prayerSilentChannelId, false) => (
          name: 'Waktu salat tanpa suara',
          description: 'Menampilkan waktu salat dan pengingat tanpa suara',
        ),
        (_, true) => (
          name: 'Test notification',
          description: 'Sent when you test notifications in Settings',
        ),
        (_, false) => (
          name: 'Tes notifikasi',
          description: 'Dikirim saat mencoba notifikasi di Pengaturan',
        ),
      };

  Future<void> init() async {
    if (_initialized) return;

    TimezoneDatabase.ensureInitialized();

    const AndroidInitializationSettings androidInitSettings =
        AndroidInitializationSettings('@drawable/ic_stat_solatify');

    const DarwinInitializationSettings iosInitSettings =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidInitSettings,
      iOS: iosInitSettings,
    );

    final didInit = await _flutterLocalNotificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint('Notification tapped with payload: ${response.payload}');
        _handleNotificationTap(response.payload);
      },
    );

    debugPrint('flutter_local_notifications initialized: $didInit');

    // Create Android notification channel explicitly (Android 8+)
    await _createNotificationChannel();

    _initialized = true;
    debugPrint('NotificationService fully initialized');

    // iOS hands over the tapped notification on its own time, which can be
    // after the app chose its first page. From here on taps come through
    // [_handleNotificationTap].
    if (defaultTargetPlatform == TargetPlatform.iOS && _startedWithoutRoute) {
      final route = await takeLaunchRoute();
      if (route != null) goRouter.go(route);
    }
  }

  void _handleNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;

    if (_isPrayerNotificationPayload(payload)) {
      goRouter.go(notificationRoute(payload.toLowerCase()));
    }
  }

  /// The page of the notification or widget that started the app, or null.
  /// Asked at the start of the app: while it runs a tap opens its page
  /// directly.
  Future<String?> takeLaunchRoute() async {
    final route = await _readLaunchRoute();
    _startedWithoutRoute = route == null;
    return route;
  }

  Future<String?> _readLaunchRoute() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final route = await _androidPrayerAlarmChannel.invokeMethod<String>(
          'takeOpenedRoute',
        );
        if (route != null) return route;
      }
      final launch = await _flutterLocalNotificationsPlugin
          .getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      return launch != null &&
              launch.didNotificationLaunchApp &&
              payload != null &&
              _isPrayerNotificationPayload(payload)
          ? notificationRoute(payload.toLowerCase())
          : null;
    } catch (e) {
      debugPrint('Error reading the page to open: $e');
      return null;
    }
  }

  bool _isPrayerNotificationPayload(String payload) {
    return const {
      ...prayerNotificationKeys,
      suhoorNotificationKey,
      adhanEndsNotificationKey,
      adhanPausesNotificationKey,
      adhanReturnsNotificationKey,
      ramadanEndKey,
      morningDhikrKey,
      eveningDhikrKey,
      kahfKey,
      mondayFastKey,
      thursdayFastKey,
      arafahFastKey,
      tasuaFastKey,
      ashuraFastKey,
      whiteDaysFastKey,
      khatamKey,
      lastThirdKey,
    }.contains(prayerOfEndsKey(payload.toLowerCase()) ?? payload.toLowerCase());
  }

  Future<void> _createNotificationChannel() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final adhan = _category(_prayerChannelId);
    final beep = _category(_prayerBeepChannelId);
    final silent = _category(_prayerSilentChannelId);
    final diagnostic = _category(_diagnosticChannelId);
    final channels = [
      AndroidNotificationChannel(
        _prayerChannelId,
        adhan.name,
        description: adhan.description,
        importance: Importance.max,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('adhan'),
        enableVibration: true,
        enableLights: true,
      ),
      AndroidNotificationChannel(
        _prayerBeepChannelId,
        beep.name,
        description: beep.description,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        enableLights: true,
      ),
      AndroidNotificationChannel(
        _prayerSilentChannelId,
        silent.name,
        description: silent.description,
        importance: Importance.max,
        playSound: false,
        enableVibration: false,
        enableLights: true,
      ),
      AndroidNotificationChannel(
        _diagnosticChannelId,
        diagnostic.name,
        description: diagnostic.description,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        enableLights: true,
      ),
    ];

    final androidPlugin = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    for (final legacyChannelId in _legacyPrayerChannelIds) {
      await androidPlugin?.deleteNotificationChannel(
        channelId: legacyChannelId,
      );
    }
    for (final channel in channels) {
      await androidPlugin?.createNotificationChannel(channel);
    }
  }

  /// Asks for notifications and, when they are allowed, for alarms at the
  /// exact time. The second question is a page of the Android settings; it
  /// only comes on Android 12 after the user turned that off.
  Future<void> requestAndroidPermissions() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final androidImplementation = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidImplementation == null) return;

    final notifGranted = await androidImplementation
        .requestNotificationsPermission();
    debugPrint('Android POST_NOTIFICATIONS permission granted: $notifGranted');
    if (notifGranted == false) return;

    final alarmGranted = await androidImplementation
        .requestExactAlarmsPermission();
    final canScheduleExact = await androidImplementation
        .canScheduleExactNotifications();
    _canUseExactAlarms = canScheduleExact ?? alarmGranted ?? false;
    debugPrint(
      'Android exact alarm request result: $alarmGranted, '
      'can schedule exact: $canScheduleExact',
    );
  }

  /// True when notifications may be shown, asking for permission first if
  /// it has not been granted. Does not open the system settings; callers do
  /// that only when this returns false (permission denied).
  Future<bool> ensureNotificationPermission() async {
    try {
      await _ensureInitialized();
      if (await _areNotificationsEnabled()) return true;
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await requestIosPermissions();
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        final granted = await _flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
        return granted ?? await _areNotificationsEnabled();
      }
      return true;
    } catch (e) {
      debugPrint('Error ensuring notification permission: $e');
      return false;
    }
  }

  /// Whether the user turned off the Android category that prayer
  /// notifications with [soundMode] belong to. Nothing sounds or shows then.
  Future<bool> isPrayerCategoryOff(String soundMode) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final channels = await _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.getNotificationChannels();
      final channelId = switch (soundMode) {
        'silent' => _prayerSilentChannelId,
        'beep' => _prayerBeepChannelId,
        _ => _prayerChannelId,
      };
      return channels?.any(
            (channel) =>
                channel.id == channelId &&
                channel.importance == Importance.none,
          ) ??
          false;
    } catch (e) {
      debugPrint('Error reading notification categories: $e');
      return false;
    }
  }

  Future<bool> _areNotificationsEnabled() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImplementation = _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await androidImplementation?.areNotificationsEnabled() ?? true;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final nativeEnabled = await _iosSettingsChannel.invokeMethod<bool>(
        'areNotificationsEnabled',
      );
      if (nativeEnabled != null) return nativeEnabled;

      final iosImplementation = _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final permissions = await iosImplementation?.checkPermissions();
      return permissions?.isEnabled ?? true;
    }

    return true;
  }

  AndroidScheduleMode _androidScheduleMode() {
    if (_canUseExactAlarms) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }

    debugPrint(
      'Exact alarm permission denied; falling back to inexact scheduling.',
    );
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  bool _isExactAlarmPermissionError(Object error) {
    if (error is! PlatformException) return false;

    final code = error.code.toLowerCase();
    final message = error.message?.toLowerCase() ?? '';
    return code.contains('exact') ||
        code.contains('alarm') ||
        message.contains('exact alarm') ||
        message.contains('schedule_exact_alarm');
  }

  /// Ensures init() has been called before any notification operation.
  Future<void> _ensureInitialized() async {
    if (!_initialized) {
      await init();
    }
  }

  Future<void> _refreshExactAlarmCapability() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final androidImplementation = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    final canScheduleExact = await androidImplementation
        ?.canScheduleExactNotifications();
    if (canScheduleExact != null) {
      _canUseExactAlarms = canScheduleExact;
    }
  }

  /// [time] on the clock of the prayer location, falling back to the
  /// device's own.
  static DateTime _onClockOf(String timezoneName, DateTime time) {
    try {
      return tz.TZDateTime.from(time, tz.getLocation(timezoneName));
    } catch (_) {
      return time;
    }
  }

  static String getPrayerNameInIndonesian(String prayerKey) {
    switch (prayerKey) {
      case 'subuh':
        return 'Subuh';
      case 'dzuhur':
        return 'Dzuhur';
      case 'ashar':
        return 'Ashar';
      case 'magrib':
        return 'Magrib';
      case 'isya':
        return 'Isya';
      default:
        return prayerKey;
    }
  }

  static String _prayerDisplayName(
    String prayerKey,
    bool isEnglish, {
    bool isFriday = false,
  }) {
    // On Friday the Dhuhr time is also when Jumu'ah is prayed; Dhuhr stays
    // in the name because many (travellers, women, the sick) pray Dhuhr.
    if (isFriday && prayerKey == 'dzuhur') {
      return isEnglish ? 'Dhuhr (Jumu\'ah)' : 'Dzuhur (Jumat)';
    }
    if (!isEnglish) return getPrayerNameInIndonesian(prayerKey);
    switch (prayerKey) {
      case 'subuh':
        return 'Fajr';
      case 'dzuhur':
        return 'Dhuhr';
      case 'ashar':
        return 'Asr';
      case 'magrib':
        return 'Maghrib';
      case 'isya':
        return 'Isha';
      default:
        return prayerKey;
    }
  }

  /// The town of [location] without province and country: a title gets one
  /// line, and Android cuts off the rest. A place that nobody could name is
  /// "GPS -6.99, 110.42", where the comma stands between the coordinates.
  static String _town(String location) =>
      location.startsWith('GPS ') ? location : location.split(',').first.trim();

  /// Title of a prayer notification. [reminderMinutes] marks the reminder
  /// sent that many minutes before the prayer time.
  static String getNotificationTitle(
    String prayerKey,
    String location, {
    bool isEnglish = false,
    int? reminderMinutes,
    bool isFriday = false,
    bool withAdhan = true,
  }) {
    if (prayerKey == adhanEndsNotificationKey) {
      return withAdhan
          ? (isEnglish
                ? 'The adhan stops tomorrow'
                : 'Adzan akan berhenti besok')
          : (isEnglish
                ? 'Prayer reminders stop tomorrow'
                : 'Pengingat salat akan berhenti besok');
    }
    if (prayerKey == adhanPausesNotificationKey) {
      return withAdhan
          ? (isEnglish
                ? 'No adhan from tomorrow'
                : 'Mulai besok tidak ada adzan')
          : (isEnglish
                ? 'No prayer reminders from tomorrow'
                : 'Mulai besok tidak ada pengingat salat');
    }
    if (prayerKey == adhanReturnsNotificationKey) {
      return withAdhan
          ? (isEnglish
                ? 'The adhan can sound again tomorrow'
                : 'Besok adzan bisa berbunyi lagi')
          : (isEnglish
                ? 'Prayer reminders can start again tomorrow'
                : 'Besok pengingat salat bisa dimulai lagi');
    }
    if (prayerKey == ramadanEndKey) {
      return isEnglish
          ? 'Is tomorrow still a day of fasting?'
          : 'Besok masih puasa?';
    }
    if (prayerKey == suhoorNotificationKey) {
      return isEnglish
          ? 'Suhoor: Fajr in $reminderMinutes min - ${_town(location)}'
          : 'Sahur: Subuh $reminderMinutes menit lagi - ${_town(location)}';
    }
    switch (prayerKey) {
      case morningDhikrKey:
        return isEnglish ? 'Morning dhikr' : 'Dzikir pagi';
      case eveningDhikrKey:
        return isEnglish ? 'Evening dhikr' : 'Dzikir petang';
      case kahfKey:
        return 'Surah Al-Kahf';
      case mondayFastKey:
        return isEnglish ? 'Monday fast' : 'Puasa sunnah Senin';
      case thursdayFastKey:
        return isEnglish ? 'Thursday fast' : 'Puasa sunnah Kamis';
      case arafahFastKey:
        return isEnglish ? 'Fast of Arafah' : 'Puasa Arafah';
      case tasuaFastKey:
        return isEnglish ? 'Fast of Tasu\'a' : 'Puasa Tasua';
      case ashuraFastKey:
        return isEnglish ? 'Fast of Ashura' : 'Puasa Asyura';
      case whiteDaysFastKey:
        return isEnglish ? 'Fast of the white days' : 'Puasa Ayyamul Bidh';
      case khatamKey:
        return isEnglish ? 'Finish the Qur\'an' : 'Target khatam';
      case lastThirdKey:
        return isEnglish
            ? 'Last third of the night'
            : 'Sepertiga malam terakhir';
    }
    final endingPrayer = prayerOfEndsKey(prayerKey);
    final prayerName = _prayerDisplayName(
      endingPrayer ?? prayerKey,
      isEnglish,
      isFriday: isFriday,
    );
    if (endingPrayer != null) {
      return isEnglish
          ? 'Have you prayed $prayerName?'
          : 'Sudah salat $prayerName?';
    }
    if (reminderMinutes != null) {
      return isEnglish
          ? '$prayerName in $reminderMinutes min - ${_town(location)}'
          : '$prayerName $reminderMinutes menit lagi - ${_town(location)}';
    }
    return isEnglish
        ? '$prayerName time - ${_town(location)}'
        : 'Waktu $prayerName - ${_town(location)}';
  }

  /// [detail] is what only the app can word: what to read that day for
  /// [khatamKey], the Hijri date of a fast that follows it, and from when there are prayer times again for
  /// [adhanPausesNotificationKey]. A reminder of a fast comes the evening
  /// before, or [afterMidnight] where the sun sets that late.
  static String getNotificationMessage(
    String prayerKey,
    String location,
    String prayerTime, {
    bool isEnglish = false,
    int? reminderMinutes,
    bool isFriday = false,
    bool afterMidnight = false,
    String? detail,
  }) {
    if (prayerKey == adhanEndsNotificationKey) {
      return isEnglish
          ? 'Open Solatify to keep it scheduled.'
          : 'Buka Solatify supaya tetap dijadwalkan.';
    }
    if (prayerKey == adhanPausesNotificationKey) {
      final why = isEnglish
          ? 'The sun will not rise or set as usual in $location, so the times '
                'cannot be calculated. Follow your local mosque.'
          : 'Matahari di $location tidak terbit atau tidak terbenam seperti '
                'biasa, jadi jadwalnya tidak bisa dihitung. Ikuti jadwal '
                'masjid setempat.';
      return detail == null ? why : '$why $detail';
    }
    if (prayerKey == adhanReturnsNotificationKey) {
      return isEnglish
          ? 'Open Solatify today to schedule the prayer times of $location.'
          : 'Buka Solatify hari ini supaya waktu salat di $location '
                'dijadwalkan.';
    }
    if (prayerKey == ramadanEndKey) {
      return isEnglish
          ? 'Tap to answer, so that the suhoor reminder is on the right day.'
          : 'Ketuk untuk menjawab, supaya pengingat sahur tepat harinya.';
    }
    if (prayerKey == suhoorNotificationKey) {
      return isEnglish
          ? 'Suhoor in $location ends at Fajr: $prayerTime.'
          : 'Sahur di wilayah $location berakhir saat Subuh: $prayerTime.';
    }
    final fastingDay = afterMidnight
        ? (isEnglish ? 'Today' : 'Hari ini')
        : (isEnglish ? 'Tomorrow' : 'Besok');
    switch (prayerKey) {
      case morningDhikrKey:
        return isEnglish
            ? 'Tap to open the morning dhikr.'
            : 'Ketuk untuk membuka bacaan dzikir pagi.';
      case eveningDhikrKey:
        return isEnglish
            ? 'Tap to open the evening dhikr.'
            : 'Ketuk untuk membuka bacaan dzikir petang.';
      case kahfKey:
        return isEnglish
            ? 'Today is Friday. Tap to open Surah Al-Kahf.'
            : 'Hari ini Jumat. Ketuk untuk membuka Surah Al-Kahf.';
      case mondayFastKey:
        return isEnglish
            ? '$fastingDay is Monday. For those who wish to fast, Fajr is at $prayerTime.'
            : '$fastingDay Senin. Bagi yang ingin berpuasa, Subuh pukul $prayerTime.';
      case thursdayFastKey:
        return isEnglish
            ? '$fastingDay is Thursday. For those who wish to fast, Fajr is at $prayerTime.'
            : '$fastingDay Kamis. Bagi yang ingin berpuasa, Subuh pukul $prayerTime.';
      case arafahFastKey || tasuaFastKey || ashuraFastKey || whiteDaysFastKey:
        final isArafah = prayerKey == arafahFastKey;
        return isEnglish
            ? '$fastingDay is $detail. For those who wish to fast'
                  '${isArafah ? ' and are not on Hajj' : ''}, Fajr is at '
                  '$prayerTime. This is the date in the app\'s calendar and may '
                  'differ by a day from the one announced where you live.'
            : '$fastingDay $detail. Bagi yang ingin berpuasa'
                  '${isArafah ? ' dan tidak sedang berhaji' : ''}, Subuh pukul '
                  '$prayerTime. Tanggal ini menurut kalender di aplikasi, bisa '
                  'beda 1 hari dari penetapan di tempatmu.';
      case khatamKey:
        return isEnglish
            ? '$detail. Tap to open the Qur\'an.'
            : '$detail. Ketuk untuk membuka Al-Qur\'an.';
      case lastThirdKey:
        return isEnglish
            ? 'It lasts until Fajr at $prayerTime.'
            : 'Berlangsung sampai Subuh pukul $prayerTime.';
    }
    if (prayerOfEndsKey(prayerKey) case final prayer?) {
      return _prayerEndsMessage(prayer, prayerTime, isEnglish: isEnglish);
    }
    final prayerName = _prayerDisplayName(
      prayerKey,
      isEnglish,
      isFriday: isFriday,
    );
    if (reminderMinutes != null) {
      // Before the prayer time: must not say the time has started.
      return isEnglish
          ? '$prayerName in $location begins at $prayerTime. Get ready to pray.'
          : 'Waktu salat $prayerName di wilayah $location masuk pukul $prayerTime. Bersiaplah untuk salat.';
    }
    if (isFriday && prayerKey == 'dzuhur') {
      return isEnglish
          ? 'It is now Dhuhr time in $location ($prayerTime). Today is Friday: time for Jumu\'ah for those who attend it.'
          : 'Telah masuk waktu Dzuhur di wilayah $location pada pukul $prayerTime. Hari ini Jumat: waktu salat Jumat bagi yang menunaikannya.';
    }
    if (isEnglish) {
      switch (prayerKey) {
        case 'subuh':
          return 'It is now time for Fajr in $location ($prayerTime). Get ready for the Fajr prayer.';
        case 'dzuhur':
          return 'It is now time for Dhuhr in $location ($prayerTime). Take a moment to pray Dhuhr.';
        case 'ashar':
          return 'It is now time for Asr in $location ($prayerTime). Don\'t miss the Asr prayer.';
        case 'magrib':
          return 'It is now time for Maghrib in $location ($prayerTime). Break your fast (if fasting) and pray Maghrib.';
        case 'isya':
          return 'It is now time for Isha in $location ($prayerTime). Complete the Isha prayer before you sleep.';
        default:
          return 'It is now time for $prayerName in $location ($prayerTime).';
      }
    }
    switch (prayerKey) {
      case 'subuh':
        return 'Telah masuk waktu salat Subuh di wilayah $location pada pukul $prayerTime. Mulailah persiapan untuk menunaikan ibadah Subuh.';
      case 'dzuhur':
        return 'Telah masuk waktu salat Dzuhur di wilayah $location pada pukul $prayerTime. Segera tunaikan salat Dzuhur.';
      case 'ashar':
        return 'Telah masuk waktu salat Ashar di wilayah $location pada pukul $prayerTime. Jangan lewatkan waktu salat Ashar.';
      case 'magrib':
        return 'Telah masuk waktu salat Magrib di wilayah $location pada pukul $prayerTime. Bukalah puasa (jika sedang berpuasa) dan segera salat Magrib.';
      case 'isya':
        return 'Telah masuk waktu salat Isya di wilayah $location pada pukul $prayerTime. Sempurnakan ibadah Isya sebelum tidur.';
      default:
        return 'Telah masuk waktu salat $prayerName di wilayah $location pada pukul $prayerTime.';
    }
  }

  static String _prayerEndsMessage(
    String prayer,
    String endsAt, {
    required bool isEnglish,
  }) {
    if (prayer == 'isya') {
      // Not that the time of Isha ends then: scholars differ on that.
      return isEnglish
          ? 'The middle of the night, counted from Maghrib to Fajr, is at '
                '$endsAt.'
          : 'Pertengahan malam, dihitung dari Magrib sampai Subuh, pukul '
                '$endsAt.';
    }
    if (prayer == 'subuh') {
      return isEnglish
          ? 'Its time ends at $endsAt, at sunrise.'
          : 'Waktunya berakhir pukul $endsAt, saat matahari terbit.';
    }
    final next = _prayerDisplayName(switch (prayer) {
      'dzuhur' => 'ashar',
      'ashar' => 'magrib',
      _ => 'isya',
    }, isEnglish);
    return isEnglish
        ? 'Its time ends at $endsAt, when $next begins.'
        : 'Waktunya berakhir pukul $endsAt, saat masuk waktu $next.';
  }

  Future<void> schedulePrayerNotification({
    required String prayerKey,
    required String location,
    required String prayerTime,
    required DateTime notificationTime,
    required String timezoneName,
    required int notificationId,
    bool isReminder = false,
    String? detail,
    String soundMode = 'adhan',
    bool isEnglish = false,
    int? reminderMinutes,
    DateTime? logDate,
    bool refreshExactAlarmCapability = true,
    bool requestIosPermission = true,
  }) async {
    try {
      await _ensureInitialized();
      if (refreshExactAlarmCapability) {
        await _refreshExactAlarmCapability();
      }

      if (requestIosPermission && defaultTargetPlatform == TargetPlatform.iOS) {
        final granted = await requestIosPermissions();
        if (!granted) {
          await recordScheduleFailure(
            reason: 'iOS notification permission denied',
            permissionStatus:
                NotificationReadinessStatus.needsNotificationPermission.name,
          );
          debugPrint('Skipping iOS prayer schedule; notification denied.');
          return;
        }
      }

      final minutesBefore = isReminder
          ? reminderMinutes ??
                _minutesBeforePrayer(prayerTime, notificationTime)
          : null;
      final (:title, :body) = _prayerNotificationText(
        prayerKey: prayerKey,
        location: location,
        prayerTime: prayerTime,
        notificationTime: notificationTime,
        timezoneName: timezoneName,
        isEnglish: isEnglish,
        reminderMinutes: minutesBefore,
        detail: detail,
        soundMode: soundMode,
      );
      final notificationDetails = _prayerNotificationDetails(
        soundMode,
        prayerKey: prayerKey,
        isReminder: isReminder,
      );
      final payload = notificationPayload(prayerKey, logDate);

      if (defaultTargetPlatform == TargetPlatform.android) {
        final prayerLocation = tz.getLocation(timezoneName);
        final scheduledDate = tz.TZDateTime.from(
          notificationTime,
          prayerLocation,
        );
        final scheduledNatively = await scheduleAndroidPrayerAlarm(
          prayerKey: prayerKey,
          title: title,
          body: body,
          scheduledAt: scheduledDate,
          notificationId: notificationId,
          isReminder: isReminder,
          soundMode: soundMode,
          language: isEnglish ? 'en' : 'id',
        );
        if (scheduledNatively) {
          await _flutterLocalNotificationsPlugin.cancel(id: notificationId);
          debugPrint(
            'Native Android prayer alarm scheduled for $notificationTime '
            'timezone=$timezoneName: $title',
          );
          return;
        }
        debugPrint(
          'Native Android prayer alarm unavailable; falling back to plugin scheduling.',
        );
      }

      final prayerLocation = tz.getLocation(timezoneName);
      final scheduledDate = tz.TZDateTime.from(
        notificationTime,
        prayerLocation,
      );

      final scheduleMode = _androidScheduleMode();
      try {
        await _flutterLocalNotificationsPlugin.zonedSchedule(
          id: notificationId,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: notificationDetails,
          androidScheduleMode: scheduleMode,
          payload: payload,
        );
      } catch (e) {
        if (scheduleMode != AndroidScheduleMode.exactAllowWhileIdle ||
            !_isExactAlarmPermissionError(e)) {
          rethrow;
        }

        _canUseExactAlarms = false;
        debugPrint(
          'Exact alarm scheduling failed; retrying prayer notification '
          'with inexact scheduling: $e',
        );
        await _flutterLocalNotificationsPlugin.zonedSchedule(
          id: notificationId,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      }
      debugPrint(
        'Prayer notification scheduled for $notificationTime '
        'timezone=$timezoneName: $title',
      );
    } catch (e, stack) {
      debugPrint('Error scheduling prayer notification: $e\n$stack');
      rethrow;
    }
  }

  /// [reminderMinutes] is null for the adhan itself.
  ({String title, String body}) _prayerNotificationText({
    required String prayerKey,
    required String location,
    required String prayerTime,
    required DateTime notificationTime,
    required String timezoneName,
    required bool isEnglish,
    required int? reminderMinutes,
    required String? detail,
    required String soundMode,
  }) {
    final comesAt = _onClockOf(timezoneName, notificationTime);
    final isFriday = comesAt.weekday == DateTime.friday;
    return (
      title: getNotificationTitle(
        prayerKey,
        location,
        isEnglish: isEnglish,
        reminderMinutes: reminderMinutes,
        isFriday: isFriday,
        withAdhan: soundMode == SettingsState.defaultNotificationSoundMode,
      ),
      body: getNotificationMessage(
        prayerKey,
        location,
        prayerTime,
        isEnglish: isEnglish,
        reminderMinutes: reminderMinutes,
        isFriday: isFriday,
        // Never in the evening of a polar winter, where the sun can set at noon.
        afterMidnight: comesAt.hour < 6,
        detail: detail,
      ),
    );
  }

  /// Minutes from [notificationTime] to the prayer at [prayerTime] ("HH:mm").
  static int _minutesBeforePrayer(
    String prayerTime,
    DateTime notificationTime,
  ) {
    final parts = prayerTime.split(':');
    final hour = int.tryParse(parts.first) ?? notificationTime.hour;
    final minute = parts.length > 1
        ? int.tryParse(parts[1]) ?? notificationTime.minute
        : notificationTime.minute;
    var diff =
        (hour * 60 + minute) -
        (notificationTime.hour * 60 + notificationTime.minute);
    if (diff <= 0) diff += 24 * 60; // Reminder before midnight, prayer after.
    return diff;
  }

  NotificationDetails _prayerNotificationDetails(
    String soundMode, {
    required String prayerKey,
    required bool isReminder,
  }) {
    // A reminder comes before the prayer time, so it must not sound like the
    // adhan: in adhan mode it uses the short notification sound instead.
    final mode = isReminder && soundMode == 'adhan' ? 'beep' : soundMode;
    switch (mode) {
      case 'silent':
        final category = _category(_prayerSilentChannelId);
        return NotificationDetails(
          android: AndroidNotificationDetails(
            _prayerSilentChannelId,
            category.name,
            channelDescription: category.description,
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: false,
            playSound: false,
            enableLights: true,
            icon: '@drawable/ic_stat_solatify',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: false,
          ),
        );
      // A notification itself cannot ring; the service on Android does.
      case 'beep' || ringSoundMode:
        final category = _category(_prayerBeepChannelId);
        return NotificationDetails(
          android: AndroidNotificationDetails(
            _prayerBeepChannelId,
            category.name,
            channelDescription: category.description,
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            enableLights: true,
            icon: '@drawable/ic_stat_solatify',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        );
      default:
        final category = _category(_prayerChannelId);
        return NotificationDetails(
          android: AndroidNotificationDetails(
            _prayerChannelId,
            category.name,
            channelDescription: category.description,
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('adhan'),
            enableLights: true,
            icon: '@drawable/ic_stat_solatify',
          ),
          // iOS caps notification sounds at 30 seconds, so the bundled
          // sound is the first 29 seconds of the adhan. The full adhan is
          // played in-app (see AppDelegate.swift) when the notification
          // arrives in the foreground or is tapped. Fajr has a recording of
          // its own; its opening has the same words but another voice.
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            sound: prayerKey == 'subuh'
                ? 'adhan_fajr_short.caf'
                : 'adhan_short.caf',
            threadIdentifier: iosAdhanThreadIdentifier,
          ),
        );
    }
  }

  Future<NotificationReadiness> getReadinessStatus() async {
    try {
      await _ensureInitialized();
      await _refreshExactAlarmCapability();
      final notificationsEnabled = await _areNotificationsEnabled();

      if (!notificationsEnabled) {
        return NotificationReadiness.needsNotificationPermission();
      }

      if (defaultTargetPlatform == TargetPlatform.android &&
          !_canUseExactAlarms) {
        return NotificationReadiness.inexactScheduling();
      }

      return NotificationReadiness.ready();
    } catch (e) {
      debugPrint('Error checking notification readiness: $e');
      return NotificationReadiness.unknown();
    }
  }

  NotificationHistoryEntry getNotificationHistory() {
    final raw = HiveService.getSetting(HiveConstants.notificationHistoryKey);
    if (raw is Map) return NotificationHistoryEntry.fromJson(raw);
    return const NotificationHistoryEntry();
  }

  Future<void> recordScheduleSuccess({
    required int scheduledCount,
    required String permissionStatus,
  }) async {
    final current = getNotificationHistory();
    final next = current.copyWith(
      lastScheduledAt: DateTime.now(),
      lastScheduledCount: scheduledCount,
      lastPermissionStatus: permissionStatus,
    );
    await HiveService.noteSetting(
      HiveConstants.notificationHistoryKey,
      next.toJson(),
    );
  }

  Future<void> recordScheduleFailure({
    required String reason,
    String? permissionStatus,
  }) async {
    final current = getNotificationHistory();
    final next = current.copyWith(
      lastFailedAt: DateTime.now(),
      lastFailedReason: reason,
      lastPermissionStatus: permissionStatus,
    );
    await HiveService.noteSetting(
      HiveConstants.notificationHistoryKey,
      next.toJson(),
    );
  }

  Future<void> showTestNotification() async {
    try {
      await _ensureInitialized();

      final title = _isEnglish
          ? 'Solatify test notification'
          : 'Tes notifikasi Solatify';
      final body = _isEnglish
          ? 'If you see this, prayer reminders are ready to use.'
          : 'Jika notifikasi ini muncul, pengingat salat siap digunakan.';

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final shownNatively = await _iosSettingsChannel.invokeMethod<bool>(
          'showTestNotification',
          {'title': title, 'body': body},
        );
        if (shownNatively == true) {
          debugPrint('Native iOS test notification sent');
          return;
        }
        debugPrint(
          'Native iOS test notification unavailable; falling back to plugin.',
        );
      }

      final notificationId = DateTime.now().millisecondsSinceEpoch.remainder(
        1000000,
      );

      final category = _category(_diagnosticChannelId);
      final AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
            _diagnosticChannelId,
            category.name,
            channelDescription: category.description,
            importance: Importance.max,
            priority: Priority.high,
            enableVibration: true,
            playSound: true,
            enableLights: true,
            icon: '@drawable/ic_stat_solatify',
          );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _flutterLocalNotificationsPlugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: 'test_notification',
      );
      debugPrint(
        'Test notification sent: id=$notificationId channel=$_diagnosticChannelId',
      );
    } catch (e, stack) {
      debugPrint('Error showing test notification: $e\n$stack');
      rethrow;
    }
  }

  Future<void> cancelNotification(int notificationId) async {
    try {
      await cancelAndroidPrayerAlarm(notificationId);
      await _flutterLocalNotificationsPlugin.cancel(id: notificationId);
      debugPrint('Notification $notificationId cancelled');
    } catch (e) {
      debugPrint('Error cancelling notification: $e');
    }
  }

  Future<void> cancelAllNotifications() async {
    try {
      await cancelAllAndroidPrayerAlarms();
      await _flutterLocalNotificationsPlugin.cancelAll();
      debugPrint('All notifications cancelled');
    } catch (e) {
      debugPrint('Error cancelling all notifications: $e');
    }
  }

  /// Retrieves pending scheduled notifications for debugging and observability.
  /// Returns the count of notifications awaiting delivery.
  Future<int> getPendingNotificationsCount() async {
    try {
      final pendingNotifications = await _flutterLocalNotificationsPlugin
          .pendingNotificationRequests();
      final count = pendingNotifications.length;

      debugPrint('Pending scheduled notifications: $count');
      return count;
    } catch (e) {
      debugPrint('Error retrieving pending notifications: $e');
      return 0;
    }
  }

  Future<List<int>> getPendingNotificationIds() async {
    try {
      final pendingNotifications = await _flutterLocalNotificationsPlugin
          .pendingNotificationRequests();
      final nativeIds = await getPendingAndroidPrayerAlarmIds();
      final ids = <int>{
        ...pendingNotifications.map((request) => request.id),
        ...nativeIds,
      }.toList()..sort();

      debugPrint('Pending scheduled notification IDs: $ids');
      return ids;
    } catch (e) {
      debugPrint('Error retrieving pending notification IDs: $e');
      return const [];
    }
  }
}
