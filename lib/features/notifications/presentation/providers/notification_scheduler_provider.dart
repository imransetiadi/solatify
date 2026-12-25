import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/performance/performance_tuning.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_question_provider.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/prayer_ends_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/khatam_text.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

/// Days to look ahead for the return of the prayer times: more than half a
/// year, the longest that the sun can stay up or away.
const int _longestTimeWithoutTimes = 200;

class NotificationSchedulerNotifier extends StateNotifier<void> {
  NotificationSchedulerNotifier(this._ref) : super(null) {
    _initializeNotifications();
  }
  final Ref _ref;
  Timer? _schedulingTimer;
  final Map<int, String> _scheduledNotificationKeysById = {};

  // The first sync after a cold start is a full sync, so alarms for prayers
  // that were turned off meanwhile are cancelled.
  bool _fullSyncRequested = true;
  bool _pluginInitialized = false;
  ProviderSubscription<PrayerTimesStateEntity>? _prayerTimesSubscription;
  ProviderSubscription<LocationEntity>? _locationSubscription;
  ProviderSubscription<bool>? _phoneClockSubscription;
  ProviderSubscription<SettingsState>? _settingsSubscription;
  ProviderSubscription<KhatamPlan?>? _khatamSubscription;
  ProviderSubscription<ExcusedDays>? _excusedDaysSubscription;

  /// Follows the tracker only while [ExtraReminder.prayerEnds] is on.
  StreamSubscription<void>? _ticksSubscription;

  /// The prayers of yesterday and today that were ticked when the reminders
  /// were last planned.
  Set<String> _ticked = const {};
  bool _schedulingInProgress = false;
  bool _rescheduleRequested = false;

  /// [force] re-syncs every managed notification: anything not wanted any
  /// more is cancelled and the rest is rescheduled. (Previously force cleared
  /// the known-active map, so nothing was ever cancelled and prayers turned
  /// off in Settings kept firing.)
  Future<void> refreshSchedules({bool force = false}) async {
    if (force) _fullSyncRequested = true;
    if (!_pluginInitialized) {
      // Startup init failed earlier; retry it (this also registers the
      // listeners and runs the first sync) instead of giving up for good.
      await _initializeNotifications();
      return;
    }
    _ensureAuditTimer();
    await _scheduleAllNotifications();
  }

  /// Periodic safety net; restarted here because cancelling all
  /// notifications stops it.
  void _ensureAuditTimer() {
    if (_schedulingTimer?.isActive ?? false) return;
    _schedulingTimer = Timer.periodic(
      PerformanceTuning.notificationScheduleAuditInterval,
      (_) => _scheduleAllNotifications(),
    );
  }

  Future<void> _initializeNotifications() async {
    try {
      await NotificationService().useLanguage(
        isEnglish: _ref.read(settingsProvider).language == 'en',
      );
      await NotificationService().init();
      _pluginInitialized = true;
    } catch (e) {
      // Without the plugin nothing can be scheduled. refreshSchedules (app
      // resume, settings changes) retries the initialisation later.
      debugPrint('Error initializing notifications: $e');
      return;
    }
    try {
      _prayerTimesSubscription?.close();
      _locationSubscription?.close();
      _phoneClockSubscription?.close();
      _settingsSubscription?.close();
      _khatamSubscription?.close();
      _excusedDaysSubscription?.close();
      _prayerTimesSubscription = _ref.listen<PrayerTimesStateEntity>(
        prayerTimesProvider,
        (previous, next) {
          if (mounted) {
            _scheduleAllNotifications();
          }
        },
      );
      _locationSubscription = _ref.listen<LocationEntity>(locationProvider, (
        previous,
        next,
      ) {
        if (mounted) {
          _scheduleAllNotifications();
        }
      });
      _phoneClockSubscription = _ref.listen<bool>(uses24HoursProvider, (_, __) {
        if (mounted) {
          _scheduleAllNotifications();
        }
      });
      _settingsSubscription = _ref.listen<SettingsState>(settingsProvider, (
        previous,
        next,
      ) {
        if (!mounted) return;
        if (previous?.language != next.language) {
          unawaited(
            NotificationService().useLanguage(isEnglish: next.language == 'en'),
          );
        }
        // Answered on Home, the question needs no answer in the tray.
        if (previous != null &&
            next.ramadanLengths.keys.any(
              (year) => !previous.ramadanLengths.containsKey(year),
            )) {
          unawaited(
            NotificationService().cancelNotification(ramadanEndNotificationId),
          );
        }
        // Scheduled notifications carry their text, so a language change
        // must rewrite them.
        if (previous != null &&
            previous.language != next.language &&
            next.adhanNotificationsEnabled) {
          refreshSchedules(force: true);
          return;
        }
        // These decide which reminders come on which days.
        if (previous != null &&
            (previous.suhoorReminderMinutes != next.suhoorReminderMinutes ||
                previous.suhoorRings != next.suhoorRings ||
                !setEquals(previous.extraReminders, next.extraReminders) ||
                previous.khatamReminderMinutes != next.khatamReminderMinutes ||
                previous.lastThirdReminderMinutes !=
                    next.lastThirdReminderMinutes ||
                previous.prayerEndsReminderMinutes !=
                    next.prayerEndsReminderMinutes ||
                previous.hijri != next.hijri ||
                previous.hijriMonthsChosen != next.hijriMonthsChosen) &&
            next.adhanNotificationsEnabled) {
          _scheduleAllNotifications();
        }
        if (previous?.adhanNotificationsEnabled ==
            next.adhanNotificationsEnabled) {
          return;
        }

        if (next.adhanNotificationsEnabled) {
          refreshSchedules(force: true);
        } else {
          cancelAllNotifications();
        }
      });
      // A ticked juz changes what is left for today and the days after.
      _khatamSubscription = _ref.listen<KhatamPlan?>(khatamPlanProvider, (
        previous,
        next,
      ) {
        if (mounted &&
            _ref
                .read(settingsProvider)
                .extraReminders
                .contains(ExtraReminder.khatam)) {
          _scheduleAllNotifications();
        }
      });
      _excusedDaysSubscription = _ref.listen<ExcusedDays>(excusedDaysProvider, (
        previous,
        next,
      ) {
        if (mounted && _ticksSubscription != null) {
          _scheduleAllNotifications();
        }
      });
      _scheduleAllNotifications();

      // Re-check periodically as a safety net; provider listeners handle normal
      // location and prayer-time changes immediately.
      _ensureAuditTimer();
    } catch (e) {
      debugPrint('Error registering notification listeners: $e');
    }
  }

  Future<void> _scheduleAllNotifications() async {
    if (_schedulingInProgress) {
      _rescheduleRequested = true;
      return;
    }

    _schedulingInProgress = true;
    // From before the settings are read: whatever is cancelled later was
    // turned off after this run began.
    final generation = _cancelGeneration;
    try {
      // Without them everything would be planned a second time through the
      // plugin, and two adhans would call at once.
      if (!await NotificationService().canReachPrayerAlarms()) {
        debugPrint('No window: the planned prayers stay as they are.');
        return;
      }

      final timesState = _ref.read(prayerTimesProvider);
      final location = _ref.read(locationProvider);
      final settings = _ref.read(settingsProvider);

      if (!settings.adhanNotificationsEnabled) {
        await NotificationService().cancelAllNotifications();
        _scheduledNotificationKeysById.clear();
        return;
      }

      final readiness = await NotificationService().getReadinessStatus();
      if (readiness.status ==
          NotificationReadinessStatus.needsNotificationPermission) {
        await NotificationService().cancelAllNotifications();
        _scheduledNotificationKeysById.clear();
        return;
      }

      final today = timesState.todayTimes;
      final tomorrow = timesState.tomorrowTimes;
      final locationStr = location.label;
      final timezoneName = PrayerTimezoneService.forLocation(location);

      // Not calculated yet. Days without a sunrise or sunset do go on: the
      // adhans of the city before must be cancelled.
      if (today.isEmpty && !timesState.noTimesToday) return;

      if (_fullSyncRequested) {
        _fullSyncRequested = false;
        final pendingIds = await NotificationService()
            .getPendingNotificationIds();
        _scheduledNotificationKeysById
          ..clear()
          ..addAll(unknownActivePrayerNotifications(pendingIds));
      }

      final clock = _ref.read(clockProvider);
      final now = clock();
      Map<String, DateTime> timesOn(int day) => _timesOn(
        day,
        location: location,
        settings: settings,
        timezoneName: timezoneName,
        now: now,
      );
      final laterDays = _calculateLaterDays(timesOn);
      final asksBeforeEnd = settings.extraReminders.contains(
        ExtraReminder.prayerEnds,
      );
      final yesterday =
          asksBeforeEnd ||
              settings.extraReminders.contains(ExtraReminder.lastThird)
          ? timesOn(-1)
          : const <String, DateTime>{};
      final unprayed = await _followUnprayed(
        asksBeforeEnd
            ? prayerWindows(
                yesterday: yesterday,
                days: [today, tomorrow, ...laterDays],
                sunriseOf: (times) => sunriseAfterFajr(
                  times,
                  location: location,
                  method: settings.calculationMethod,
                  highLatitudeRule: settings.highLatitudeRule,
                ),
              )
            : null,
        now: now,
      );

      final requests = buildPrayerNotificationRequests(
        today: today,
        tomorrow: tomorrow,
        lateTimes: timesState.lateTimes,
        laterDays: laterDays,
        timesAgain: laterDays.lastOrNull?.isEmpty ?? false
            ? _timesAgain(timesOn, timezoneName: timezoneName, now: now)
            : null,
        now: now,
        enabledPrayerNotifications: settings.enabledPrayerNotifications,
        preNotificationMinutes: settings.preNotificationMinutes,
        suhoorReminderMinutes: settings.suhoorReminderMinutes,
        suhoorRings: settings.suhoorRings && NotificationService.canRing,
        extraReminders: settings.extraReminders,
        khatamPlan: _ref.read(khatamPlanProvider),
        khatamReminderMinutes: settings.khatamReminderMinutes,
        maghribYesterday: yesterday['magrib'],
        lastThirdReminderMinutes: settings.lastThirdReminderMinutes,
        unprayed: unprayed,
        prayerEndsReminderMinutes: settings.prayerEndsReminderMinutes,
        hijri: settings.hijri,
        undecidedHijri: switch (_ref.read(undecidedOfficialMonthsProvider)) {
          final months? => HijriCorrection(
            months: months,
            ramadanLengths: settings.ramadanLengths,
          ),
          null => null,
        },
      );

      final uses24Hours = _ref.read(uses24HoursProvider);
      final plan = buildPrayerNotificationSyncPlan(
        activeKeysById: _scheduledNotificationKeysById,
        requests: requests,
        now: clock(),
        // The times may all stay the same: after a restored backup, or in the
        // town next door.
        contents:
            '${settings.notificationSoundMode}:${settings.language}:'
            '$uses24Hours:$locationStr',
      );

      if (plan.requestsToSchedule.isEmpty &&
          plan.notificationIdsToCancel.isEmpty) {
        debugPrint(
          'Prayer notification schedule unchanged; skipping platform calls.',
        );
        return;
      }

      debugPrint(
        'Prayer notification sync: desired=${requests.length}, '
        'schedule=${plan.requestsToSchedule.length}, '
        'cancel=${plan.notificationIdsToCancel.length}',
      );

      debugPrint(
        'Notification readiness before prayer scheduling: '
        '${readiness.status.name} - ${readiness.title}',
      );

      // The adhan was turned off meanwhile.
      if (generation != _cancelGeneration) return;
      final isEnglish = settings.language == 'en';
      final notSetAtOnce = await NotificationService().syncAndroidPrayerAlarms(
        cancelIds: plan.notificationIdsToCancel,
        requests: plan.requestsToSchedule,
        location: locationStr,
        timezoneName: timezoneName,
        soundMode: settings.notificationSoundMode,
        isEnglish: isEnglish,
        uses24Hours: uses24Hours,
        detailOf: (request) => _detailOf(request, isEnglish: isEnglish),
      );
      if (notSetAtOnce == null) {
        for (final notificationId in plan.notificationIdsToCancel) {
          await NotificationService().cancelNotification(notificationId);
          _scheduledNotificationKeysById.remove(notificationId);
        }
      }

      for (final request in notSetAtOnce ?? plan.requestsToSchedule) {
        // Adhan turned off (cancelAllNotifications) while this sync was
        // running: stop instead of scheduling the rest of the plan.
        if (generation != _cancelGeneration) return;
        await _scheduleNotification(
          prayerKey: request.prayerKey,
          prayerTime: request.prayerTime,
          notificationTime: request.notificationTime,
          location: locationStr,
          timezoneName: timezoneName,
          notificationId: request.notificationId,
          isReminder: request.isReminder,
          detail: _detailOf(request, isEnglish: isEnglish),
          soundMode: NotificationService.soundModeOf(
            request,
            settings.notificationSoundMode,
          ),
          isEnglish: isEnglish,
          uses24Hours: uses24Hours,
          logDate: request.logDate,
        );
        // Track progress so a failure part-way through does not forget what
        // was already scheduled.
        _scheduledNotificationKeysById[request.notificationId] =
            plan.desiredKeysById[request.notificationId]!;
      }

      if (generation != _cancelGeneration) return;
      _scheduledNotificationKeysById
        ..clear()
        ..addAll(plan.desiredKeysById);

      await NotificationService().recordScheduleSuccess(
        scheduledCount: plan.desiredKeysById.length,
        permissionStatus: readiness.status.name,
      );

      debugPrint(
        'Synced ${plan.desiredKeysById.length} prayer notifications for the '
        'next $prayerNotificationHorizonDays days',
      );
    } catch (e) {
      debugPrint('Error scheduling notifications: $e');
      await NotificationService().recordScheduleFailure(reason: e.toString());
    } finally {
      _schedulingInProgress = false;
      if (_rescheduleRequested && mounted) {
        _rescheduleRequested = false;
        await _scheduleAllNotifications();
      }
    }
  }

  /// The [windows] of prayers that are not ticked in the tracker, up to
  /// [prayerEndsHorizonDays]. From now on every tick plans them again, until
  /// this is called with null.
  Future<List<PrayerWindow>> _followUnprayed(
    List<PrayerWindow>? windows, {
    required DateTime now,
  }) async {
    if (windows == null) {
      if (_ticksSubscription == null) return const [];
      unawaited(_ticksSubscription?.cancel());
      _ticksSubscription = null;
      await _removeAnsweredQuestions(const {});
      return const [];
    }

    // First of all this opens the tracker.
    final ticked = _ticked = await _readTicked();
    _ticksSubscription ??= _ref
        .read(trackerRepositoryProvider)
        .changes
        .listen((_) => _onTrackerChanged());
    final excusedDays = _ref.read(excusedDaysProvider);
    final unprayed = [
      for (final window in windows)
        if (window.day < prayerEndsHorizonDays &&
            !ticked.contains(_tick(window.logDate, window.prayer)) &&
            !excusedDays.covers(window.logDate))
          window,
    ];
    await _removeAnsweredQuestions({
      for (final window in unprayed)
        if (!now.isBefore(window.begins) && now.isBefore(window.ends))
          window.prayer,
    });
    return unprayed;
  }

  /// A dhikr that is counted writes in the tracker with every tap, so only a
  /// change of the prayers plans the reminders again.
  Future<void> _onTrackerChanged() async {
    final ticked = await _readTicked();
    if (mounted && !setEquals(ticked, _ticked)) {
      await _scheduleAllNotifications();
    }
  }

  Future<Set<String>> _readTicked() async {
    final today = scheduleDate(_ref.read(prayerTimesProvider).todayTimes);
    if (today == null) return const {};
    final repository = _ref.read(trackerRepositoryProvider);
    final ticked = <String>{};
    for (var daysAgo = 0; daysAgo <= 1; daysAgo++) {
      final day = DateTime(today.year, today.month, today.day - daysAgo);
      final log = await repository.getLogByDate(day);
      for (final prayer in prayerNotificationKeys) {
        if (log.isPrayerDone(prayer)) ticked.add(_tick(day, prayer));
      }
    }
    return ticked;
  }

  static String _tick(DateTime day, String prayer) => '${dayKey(day)} $prayer';

  /// Takes away the shown questions about all prayers but [unanswered].
  Future<void> _removeAnsweredQuestions(Set<String> unanswered) async {
    final removedIds = await NotificationService().removePrayerEndsReminders(
      except: unanswered,
    );
    // On an iPhone the one planned under the same ID is gone too.
    removedIds.forEach(_scheduledNotificationKeysById.remove);
  }

  /// Prayer times for day 2 onwards (today and tomorrow come from the prayer
  /// times provider), so notifications keep firing when the app is not
  /// opened for a few days.
  List<Map<String, DateTime?>> _calculateLaterDays(
    Map<String, DateTime> Function(int day) timesOn,
  ) {
    final days = <Map<String, DateTime?>>[];
    for (var day = 2; day < prayerNotificationHorizonDays; day++) {
      try {
        days.add(timesOn(day));
      } catch (e) {
        // Stop at the first failure; earlier days are still scheduled.
        debugPrint('Could not calculate prayer times for day +$day: $e');
        break;
      }
    }
    return days;
  }

  /// The first day with prayer times after a plan that ends in days without.
  TimesAgain? _timesAgain(
    Map<String, DateTime> Function(int day) timesOn, {
    required String timezoneName,
    required DateTime now,
  }) {
    try {
      for (
        var day = prayerNotificationHorizonDays;
        day < _longestTimeWithoutTimes;
        day++
      ) {
        if (timesOn(day).isEmpty) continue;
        return (
          day: PrayerCalculationService.cityNoon(timezoneName, now, day),
          noticeAt: PrayerCalculationService.cityNoon(
            timezoneName,
            now,
            day - 1,
          ),
        );
      }
    } catch (e) {
      debugPrint('Could not find the next day with prayer times: $e');
    }
    return null;
  }

  /// Prayer times [day] days from today, empty when the sun does not rise or
  /// not set on it.
  Map<String, DateTime> _timesOn(
    int day, {
    required LocationEntity location,
    required SettingsState settings,
    required String timezoneName,
    required DateTime now,
  }) {
    try {
      return PrayerCalculationService.calculatePrayerTimes(
        latitude: location.latitude,
        longitude: location.longitude,
        date: PrayerCalculationService.cityNoon(timezoneName, now, day),
        method: settings.calculationMethod,
        asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
        highLatitudeRule: HighLatitudeRuleKey.fromKey(
          settings.highLatitudeRule,
        ),
        timezoneName: timezoneName,
        offsets: settings.prayerOffsets,
      );
    } on SunDoesNotRiseOrSet {
      return const {};
    }
  }

  /// The part of a text that depends on more than the prayer and its time.
  String? _detailOf(
    PrayerNotificationRequest request, {
    required bool isEnglish,
  }) {
    final l = AppLocalizations(Locale(isEnglish ? 'en' : 'id'));
    if (request.khatamPart case final part?) {
      return khatamPartText(l, part, request.notificationTime);
    }
    if (request.hijriDay case (:final day, :final month)) {
      return '$day ${hijriMonthName(month, isEnglish: isEnglish)}';
    }
    if (request.timesAgainOn case final day?) {
      return l.adhanCanSoundAgain(
        DateFormat('d MMMM', isEnglish ? 'en_US' : 'id_ID').format(day),
      );
    }
    return null;
  }

  Future<void> _scheduleNotification({
    required String prayerKey,
    required DateTime prayerTime,
    required DateTime notificationTime,
    required String location,
    required String timezoneName,
    required int notificationId,
    required bool isReminder,
    required String? detail,
    required String soundMode,
    required bool isEnglish,
    required bool uses24Hours,
    required DateTime? logDate,
  }) async {
    try {
      final prayerTimeStr = formatClockTime(
        prayerTime,
        uses24Hours: uses24Hours,
      );

      // Schedule notification at prayer time
      await NotificationService().schedulePrayerNotification(
        prayerKey: prayerKey,
        location: location,
        prayerTime: prayerTimeStr,
        notificationTime: notificationTime,
        timezoneName: timezoneName,
        notificationId: notificationId,
        isReminder: isReminder,
        detail: detail,
        soundMode: soundMode,
        isEnglish: isEnglish,
        reminderMinutes: isReminder
            ? prayerTime.difference(notificationTime).inMinutes
            : null,
        logDate: logDate,
        refreshExactAlarmCapability: false,
        // Permission was already checked once for this sync; asking again
        // for each notification is redundant.
        requestIosPermission: false,
      );

      debugPrint(
        'Marked $prayerKey scheduled: ID=$notificationId at $prayerTimeStr',
      );
    } catch (e) {
      debugPrint('Error scheduling notification for $prayerKey: $e');
      rethrow;
    }
  }

  /// Bumped by [cancelAllNotifications] so a sync already in progress stops.
  int _cancelGeneration = 0;

  Future<void> cancelAllNotifications() async {
    _cancelGeneration++;
    try {
      await NotificationService().cancelAllNotifications();
      _scheduledNotificationKeysById.clear();
      _schedulingTimer?.cancel();
    } catch (e) {
      debugPrint('Error cancelling notifications: $e');
    }
  }

  @override
  void dispose() {
    _schedulingTimer?.cancel();
    _prayerTimesSubscription?.close();
    _locationSubscription?.close();
    _phoneClockSubscription?.close();
    _settingsSubscription?.close();
    _khatamSubscription?.close();
    _excusedDaysSubscription?.close();
    unawaited(_ticksSubscription?.cancel());
    super.dispose();
  }
}

final notificationSchedulerProvider =
    StateNotifierProvider<NotificationSchedulerNotifier, void>((ref) {
      return NotificationSchedulerNotifier(ref);
    });
