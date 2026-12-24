import 'package:drift/drift.dart' as drift;
import '../../domain/entities/activity.dart';
import '../../domain/repositories/activity_repository.dart';
import '../datasources/local/app_database.dart';

class DriftActivityRepository implements ActivityRepository {
  final AppDatabase _db;

  DriftActivityRepository(this._db);

  Activity _toDomain(ActivityEntry row) => Activity(
        id: row.id,
        name: row.name,
        durationMinutes: row.durationMinutes,
        isDone: row.isDone,
        createdAt: row.createdAt,
      );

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
  Future<void> addActivity(Activity activity) async {
    await _db.activityDao.insertActivity(
      ActivitiesCompanion.insert(
        id: activity.id,
        name: activity.name,
        durationMinutes: activity.durationMinutes,
        isDone: drift.Value(activity.isDone),
        createdAt: activity.createdAt,
      ),
    );
  }

  @override
  Future<void> updateActivity(Activity activity) async {
    await _db.activityDao.updateActivity(ActivityEntry(
      id: activity.id,
      name: activity.name,
      durationMinutes: activity.durationMinutes,
      isDone: activity.isDone,
      createdAt: activity.createdAt,
    ));
  }

  @override
  Future<void> deleteActivity(String id) async {
    await _db.activityDao.deleteActivity(id);
  }
}
