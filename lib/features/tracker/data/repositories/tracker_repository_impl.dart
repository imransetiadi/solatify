import '../../domain/entities/prayer_log_entity.dart';
import '../../domain/repositories/tracker_repository.dart';
import '../datasources/tracker_local_data_source.dart';
import '../models/prayer_log_dto.dart';

class TrackerRepositoryImpl implements TrackerRepository {
  const TrackerRepositoryImpl({required this.localDataSource});

  final TrackerLocalDataSource localDataSource;

  @override
  Future<PrayerLogEntity> getLogByDate(DateTime date) async {
    final dateKey = _getDateKey(date);
    final dto = await localDataSource.getLog(dateKey);

    if (dto == null) {
      return PrayerLogEntity(
        date: date,
        prayers: {
          'subuh': false,
          'dzuhur': false,
          'ashar': false,
          'magrib': false,
          'isya': false,
        },
      );
    }
    return dto;
  }

  @override
  Future<void> updatePrayerStatus(
    DateTime date,
    String prayerKey,
    bool isDone,
  ) async {
    final log = await getLogByDate(date);
    final updatedPrayers = Map<String, bool>.from(log.prayers);
    final updatedStatuses = Map<String, PrayerStatus>.from(log.prayerStatuses);
    updatedPrayers[prayerKey] = isDone;
    if (isDone) {
      updatedStatuses[prayerKey] =
          log.getPrayerStatus(prayerKey) ?? PrayerStatus.onTime;
    } else {
      updatedStatuses.remove(prayerKey);
    }

    await localDataSource.saveLog(
      PrayerLogDto(
        date: date,
        prayers: updatedPrayers,
        prayerStatuses: updatedStatuses,
        habits: log.habits,
        habitProgress: log.habitProgress,
      ),
    );
  }

  @override
  Future<void> updatePrayerStatusDetail(
    DateTime date,
    String prayerKey,
    PrayerStatus status,
  ) async {
    final log = await getLogByDate(date);
    await localDataSource.saveLog(
      PrayerLogDto.fromEntity(log.copyWithStatus(prayerKey, status)),
    );
  }

  @override
  Future<void> updateHabitStatus(
    DateTime date,
    String habitKey,
    bool isDone,
  ) async {
    final log = await getLogByDate(date);
    await localDataSource.saveLog(
      PrayerLogDto.fromEntity(log.copyWithHabit(habitKey, isDone)),
    );
  }

  @override
  Future<void> updateHabitProgress(
    DateTime date,
    String habitKey,
    int progress, {
    int? target,
  }) async {
    final log = await getLogByDate(date);
    await localDataSource.saveLog(
      PrayerLogDto.fromEntity(
        log.copyWithHabitProgress(habitKey, progress, target: target),
      ),
    );
  }

  @override
  Future<List<PrayerLogEntity>> getWeeklyLogs(DateTime endDate) {
    // 14 days: the heatmap looks back two weeks; weekly rates use the last 7.
    return getLogsBack(endDate, 14);
  }

  @override
  Future<List<PrayerLogEntity>> getLogsBack(DateTime endDate, int days) async {
    final dateKeys = <String>[
      // Calendar-day steps: subtracting 24 h can skip or repeat a date
      // around a DST change.
      for (var i = 0; i < days; i++)
        _getDateKey(DateTime(endDate.year, endDate.month, endDate.day - i)),
    ];
    return localDataSource.getLogsRange(dateKeys);
  }

  @override
  Future<DateTime?> getFirstDate() => localDataSource.getFirstDate();

  @override
  Stream<void> get changes => localDataSource.changes;

  @override
  Future<void> renameHabitKey(String oldKey, String newKey) {
    return localDataSource.renameHabitKey(oldKey, newKey);
  }

  String _getDateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}
