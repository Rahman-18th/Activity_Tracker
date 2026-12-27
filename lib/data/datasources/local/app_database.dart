import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@DataClassName('ActivityEntry')
class Activities extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get durationMinutes => integer().check(
        const CustomExpression<bool>('duration_minutes BETWEEN 1 AND 1440'),
      )();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  TextColumn get status => text().withDefault(const Constant('planned'))();
  IntColumn get actualDurationMinutes => integer().nullable()();
  DateTimeColumn get startedAt => dateTime().nullable()();
  IntColumn get elapsedSeconds => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get scheduledAt => dateTime().nullable()();
  BoolColumn get hourlyReminder =>
      boolean().withDefault(const Constant(false))();
  TextColumn get energyLevel =>
      text().withDefault(const Constant('medium'))();
  IntColumn get deferCount => integer().withDefault(const Constant(0))();
  TextColumn get remoteId => text().nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('synced'))();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('TrackingSessionEntry')
class TrackingSessions extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 100)();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get elapsedSeconds => integer().withDefault(const Constant(0))();
  RealColumn get distanceMeters => real().withDefault(const Constant(0.0))();
  IntColumn get steps => integer().withDefault(const Constant(0))();
  RealColumn get elevationGainMeters =>
      real().withDefault(const Constant(0.0))();
  RealColumn get currentElevationMeters => real().nullable()();
  TextColumn get remoteId => text().nullable()();
  TextColumn get syncStatus =>
      text().withDefault(const Constant('pendingCreate'))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('RoutePointEntry')
class RoutePoints extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sessionId =>
      text().references(TrackingSessions, #id, onDelete: KeyAction.cascade)();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get altitudeMeters => real().nullable()();
  RealColumn get accuracyMeters => real().nullable()();
  RealColumn get speedMps => real().nullable()();
  DateTimeColumn get timestamp => dateTime()();
}

@DriftAccessor(tables: [Activities, AppSettings])
class ActivityDao extends DatabaseAccessor<AppDatabase> with _$ActivityDaoMixin {
  ActivityDao(super.db);

  SimpleSelectStatement<$ActivitiesTable, ActivityEntry> _orderedActivities() {
    return select(activities)
      ..where((tbl) => tbl.deletedAt.isNull())
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.createdAt)]);
  }

  Future<List<ActivityEntry>> getAllActivities() => _orderedActivities().get();

  Stream<List<ActivityEntry>> watchAllActivities() =>
      _orderedActivities().watch();

  Future<ActivityEntry?> getActivityById(String id) {
    return (select(activities)..where((tbl) => tbl.id.equals(id)))
        .getSingleOrNull();
  }

  Future<List<ActivityEntry>> getPendingSyncActivities() {
    return (select(activities)
          ..where((tbl) => tbl.syncStatus.isNotValue('synced'))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.updatedAt)]))
        .get();
  }

  Future<int> insertActivity(ActivitiesCompanion activity) =>
      into(activities).insert(activity, mode: InsertMode.insertOrReplace);

  Future<bool> updateActivity(ActivityEntry activity) =>
      update(activities).replace(activity);

  Future<int> deleteActivity(String id) =>
      (delete(activities)..where((tbl) => tbl.id.equals(id))).go();
}

@DriftAccessor(tables: [AppSettings])
class SettingsDao extends DatabaseAccessor<AppDatabase> with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)
          ..where((tbl) => tbl.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) async {
    await into(appSettings).insert(
      AppSettingsCompanion.insert(key: key, value: value),
      mode: InsertMode.insertOrReplace,
    );
  }

  Stream<String?> watchSetting(String key) {
    return (select(appSettings)..where((tbl) => tbl.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }
}

@DriftAccessor(tables: [TrackingSessions, RoutePoints])
class TrackingDao extends DatabaseAccessor<AppDatabase> with _$TrackingDaoMixin {
  TrackingDao(super.db);

  SimpleSelectStatement<$TrackingSessionsTable, TrackingSessionEntry>
      _orderedSessions() {
    return select(trackingSessions)
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.startedAt)]);
  }

  Future<List<TrackingSessionEntry>> getAllSessions() =>
      _orderedSessions().get();

  Stream<List<TrackingSessionEntry>> watchAllSessions() =>
      _orderedSessions().watch();

  Future<TrackingSessionEntry?> getSessionById(String id) {
    return (select(trackingSessions)..where((tbl) => tbl.id.equals(id)))
        .getSingleOrNull();
  }

  Future<List<RoutePointEntry>> getPointsForSession(String sessionId) {
    return (select(routePoints)
          ..where((tbl) => tbl.sessionId.equals(sessionId))
          ..orderBy([
            (tbl) => OrderingTerm.asc(tbl.timestamp),
            (tbl) => OrderingTerm.asc(tbl.id),
          ]))
        .get();
  }

  Future<int> upsertSession(TrackingSessionsCompanion session) =>
      into(trackingSessions).insert(session, mode: InsertMode.insertOrReplace);

  Future<int> insertRoutePoint(RoutePointsCompanion point) =>
      into(routePoints).insert(point);

  Future<int> deleteSession(String id) =>
      (delete(trackingSessions)..where((tbl) => tbl.id.equals(id))).go();
}

@DriftDatabase(
  tables: [Activities, AppSettings, TrackingSessions, RoutePoints],
  daos: [ActivityDao, SettingsDao, TrackingDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(activities, activities.status);
            await m.addColumn(activities, activities.actualDurationMinutes);
            await m.addColumn(activities, activities.startedAt);
            await m.addColumn(activities, activities.elapsedSeconds);
            await customStatement(
              "UPDATE activities SET status = 'done' WHERE is_done = 1;",
            );
          }
          if (from < 3) {
            await m.addColumn(activities, activities.remoteId);
            await m.addColumn(activities, activities.version);
            await m.addColumn(activities, activities.syncStatus);
            await m.addColumn(activities, activities.updatedAt);
            await m.addColumn(activities, activities.deletedAt);
            await customStatement(
              'UPDATE activities SET updated_at = created_at WHERE updated_at IS NULL;',
            );
          }
          if (from < 4) {
            await m.addColumn(activities, activities.energyLevel);
          }
          if (from < 5) {
            await m.addColumn(activities, activities.scheduledAt);
            await m.addColumn(activities, activities.hourlyReminder);
          }
          if (from < 6) {
            await m.createTable(trackingSessions);
            await m.createTable(routePoints);
          }
          if (from < 7) {
            await m.addColumn(activities, activities.deferCount);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
        },
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'activity_tracker.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
