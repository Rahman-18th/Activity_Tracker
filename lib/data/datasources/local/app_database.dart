import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

part 'app_database.g.dart';

@DataClassName('ActivityEntry')
class Activities extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get durationMinutes => integer().check(
        const CustomExpression<bool>('duration_minutes BETWEEN 1 AND 1440'),
      )();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftAccessor(tables: [Activities, AppSettings])
class ActivityDao extends DatabaseAccessor<AppDatabase> with _$ActivityDaoMixin {
  ActivityDao(super.db);

  SimpleSelectStatement<$ActivitiesTable, ActivityEntry> _orderedActivities() {
    return select(activities)
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.createdAt)]);
  }

  Future<List<ActivityEntry>> getAllActivities() => _orderedActivities().get();

  Stream<List<ActivityEntry>> watchAllActivities() =>
      _orderedActivities().watch();

  Future<int> insertActivity(ActivitiesCompanion activity) =>
      into(activities).insert(activity, mode: InsertMode.insertOrReplace);

  Future<bool> updateActivity(ActivityEntry activity) =>
      update(activities).replace(activity);

  Future<int> deleteActivity(String id) =>
      (delete(activities)..where((tbl) => tbl.id.equals(id))).go();
}

@DriftDatabase(tables: [Activities, AppSettings], daos: [ActivityDao])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'activity_tracker.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
