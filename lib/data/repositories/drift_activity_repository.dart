import 'package:drift/drift.dart' as drift;
import '../../domain/entities/activity.dart';
import '../../domain/repositories/activity_repository.dart';
import '../../domain/repositories/activity_sync_local_store.dart';
import '../datasources/local/app_database.dart';

class DriftActivityRepository
    implements ActivityRepository, ActivitySyncLocalStore {
  final AppDatabase _db;

  DriftActivityRepository(this._db);

  Activity _toDomain(ActivityEntry row) {
    final status = ActivityStatus.fromNameOrFallback(
      row.status,
      isDoneFallback: row.isDone,
    );
    return Activity(
      id: row.id,
      name: row.name,
      durationMinutes: row.durationMinutes,
      status: status,
      actualDurationMinutes: row.actualDurationMinutes,
      startedAt: row.startedAt,
      elapsedSeconds: row.elapsedSeconds,
      createdAt: row.createdAt,
      scheduledAt: row.scheduledAt,
      hourlyReminder: row.hourlyReminder,
      energyLevel: EnergyLevel.fromNameOrFallback(row.energyLevel),
      deferCount: row.deferCount,
      remoteId: row.remoteId,
      version: row.version,
      syncStatus: SyncStatus.fromNameOrFallback(row.syncStatus),
      updatedAt: (row.updatedAt ?? row.createdAt).toUtc(),
      deletedAt: row.deletedAt?.toUtc(),
    );
  }

  ActivitiesCompanion _toCompanion(Activity activity) {
    return ActivitiesCompanion.insert(
      id: activity.id,
      name: activity.name,
      durationMinutes: activity.durationMinutes,
      isDone: drift.Value(activity.isDone),
      status: drift.Value(activity.status.name),
      actualDurationMinutes: drift.Value(activity.actualDurationMinutes),
      startedAt: drift.Value(activity.startedAt),
      elapsedSeconds: drift.Value(activity.elapsedSeconds),
      createdAt: activity.createdAt,
      scheduledAt: drift.Value(activity.scheduledAt),
      hourlyReminder: drift.Value(activity.hourlyReminder),
      energyLevel: drift.Value(activity.energyLevel.name),
      deferCount: drift.Value(activity.deferCount),
      remoteId: drift.Value(activity.remoteId),
      version: drift.Value(activity.version),
      syncStatus: drift.Value(activity.syncStatus.name),
      updatedAt: drift.Value(activity.updatedAt.toUtc()),
      deletedAt: drift.Value(activity.deletedAt?.toUtc()),
    );
  }

  ActivityEntry _toEntry(Activity activity) {
    return ActivityEntry(
      id: activity.id,
      name: activity.name,
      durationMinutes: activity.durationMinutes,
      isDone: activity.isDone,
      status: activity.status.name,
      actualDurationMinutes: activity.actualDurationMinutes,
      startedAt: activity.startedAt,
      elapsedSeconds: activity.elapsedSeconds,
      createdAt: activity.createdAt,
      scheduledAt: activity.scheduledAt,
      hourlyReminder: activity.hourlyReminder,
      energyLevel: activity.energyLevel.name,
      deferCount: activity.deferCount,
      remoteId: activity.remoteId,
      version: activity.version,
      syncStatus: activity.syncStatus.name,
      updatedAt: activity.updatedAt.toUtc(),
      deletedAt: activity.deletedAt?.toUtc(),
    );
  }

  @override
  Future<List<Activity>> getActivities() async {
    final rows = await _db.activityDao.getAllActivities();
    return rows.map(_toDomain).toList();
  }

  Stream<List<Activity>> watchActivities() {
    return _db.activityDao
        .watchAllActivities()
        .map((rows) => rows.map(_toDomain).toList());
  }

  @override
  Future<Activity?> getActivityById(String id) async {
    final row = await _db.activityDao.getActivityById(id);
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<List<Activity>> getPendingSyncActivities() async {
    final rows = await _db.activityDao.getPendingSyncActivities();
    return rows.map(_toDomain).toList();
  }

  @override
  Future<void> addActivity(Activity activity) async {
    await _db.activityDao.insertActivity(_toCompanion(activity));
  }

  @override
  Future<void> updateActivity(Activity activity) async {
    await _db.activityDao.updateActivity(_toEntry(activity));
  }

  @override
  Future<void> saveSyncedActivity(Activity activity) async {
    final normalized = activity.copyWith(
      syncStatus: SyncStatus.synced,
      updatedAt: activity.updatedAt.toUtc(),
      deletedAt: activity.deletedAt?.toUtc(),
    );
    await _db.activityDao.insertActivity(_toCompanion(normalized));
  }

  @override
  Future<void> updateSyncMetadata(Activity activity) async {
    await _db.activityDao.insertActivity(_toCompanion(activity));
  }

  @override
  Future<void> deleteActivity(String id) async {
    final existing = await _db.activityDao.getActivityById(id);
    if (existing == null) {
      return;
    }

    // Jika belum pernah dikirim ke server, hapus permanen secara lokal.
    if (existing.syncStatus == SyncStatus.pendingCreate.name) {
      await _db.activityDao.deleteActivity(id);
      return;
    }

    // Soft delete agar penghapusan ikut tersinkron ke perangkat lain.
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    await _db.activityDao.updateActivity(
      existing.copyWith(
        version: existing.version + 1,
        syncStatus: SyncStatus.pendingDelete.name,
        updatedAt: drift.Value(nowUtc),
        deletedAt: drift.Value(nowUtc),
      ),
    );
  }
}
