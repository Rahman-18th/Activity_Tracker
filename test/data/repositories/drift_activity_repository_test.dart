import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftActivityRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftActivityRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('CRUD melalui DriftActivityRepository menjaga seluruh field domain',
      () async {
    final createdAt = DateTime(2026, 12, 25, 8, 15);
    final startedAt = DateTime(2026, 12, 25, 8, 20);
    final activity = Activity(
      id: 'repo-1',
      name: 'Menulis Dokumen',
      durationMinutes: 60,
      status: ActivityStatus.inProgress,
      startedAt: startedAt,
      elapsedSeconds: 300,
      createdAt: createdAt,
    );

    expect(await repository.getActivities(), isEmpty);

    await repository.addActivity(activity);
    var list = await repository.getActivities();
    expect(list, [activity]);

    final updated = activity.copyWith(
      name: 'Menulis Dokumen Final',
      durationMinutes: 75,
      status: ActivityStatus.done,
      actualDurationMinutes: 62,
      elapsedSeconds: 3720,
      clearStartedAt: true,
    );
    await repository.updateActivity(updated);
    list = await repository.getActivities();
    expect(list, [updated]);

    await repository.deleteActivity('repo-1');
    expect(await repository.getActivities(), isEmpty);
  });

  test('watchActivities memancarkan entitas domain secara reaktif', () async {
    final activity = Activity(
      id: 'watch-1',
      name: 'Membaca',
      durationMinutes: 25,
      createdAt: DateTime(2026, 12, 25, 9, 0),
    );
    final events = <List<Activity>>[];
    final sub = repository.watchActivities().listen(events.add);

    await pumpEventQueue();
    expect(events.last, isEmpty);

    await repository.addActivity(activity);
    await pumpEventQueue();
    expect(events.last, [activity]);

    final updated = activity.copyWith(isDone: true);
    await repository.updateActivity(updated);
    await pumpEventQueue();
    expect(events.last, [updated]);

    await repository.deleteActivity(activity.id);
    await pumpEventQueue();
    expect(events.last, isEmpty);

    await sub.cancel();
  });

  test('menghapus id yang tidak ada tidak melempar error', () async {
    await expectLater(repository.deleteActivity('tidak-ada'), completes);
    expect(await repository.getActivities(), isEmpty);
  });

  test('menambahkan aktivitas dengan id sama menggantikan data sebelumnya',
      () async {
    final createdAt = DateTime(2026, 12, 25, 11, 0);
    final original = Activity(
      id: 'dup-1',
      name: 'Draft',
      durationMinutes: 15,
      createdAt: createdAt,
    );
    final replacement = original.copyWith(
      name: 'Final',
      durationMinutes: 30,
      isDone: true,
    );

    await repository.addActivity(original);
    await repository.addActivity(replacement);

    final list = await repository.getActivities();
    expect(list, [replacement]);
  });

  test('deleteActivity melakukan soft delete untuk data synced dan hard delete untuk pendingCreate',
      () async {
    final createdAt = DateTime(2026, 12, 25, 8, 0);
    final syncedItem = Activity(
      id: 'synced-del',
      name: 'Sudah di Server',
      durationMinutes: 30,
      remoteId: 'remote-1',
      version: 2,
      syncStatus: SyncStatus.synced,
      createdAt: createdAt,
      updatedAt: DateTime.utc(2026, 12, 25, 1, 0),
    );
    final offlineItem = Activity(
      id: 'offline-del',
      name: 'Belum Pernah Sync',
      durationMinutes: 15,
      syncStatus: SyncStatus.pendingCreate,
      createdAt: createdAt,
      updatedAt: DateTime.utc(2026, 12, 25, 1, 0),
    );

    await repository.addActivity(syncedItem);
    await repository.addActivity(offlineItem);

    await repository.deleteActivity(syncedItem.id);
    await repository.deleteActivity(offlineItem.id);

    expect(await repository.getActivities(), isEmpty);

    final tombstone = await repository.getActivityById(syncedItem.id);
    expect(tombstone, isNotNull);
    expect(tombstone!.syncStatus, SyncStatus.pendingDelete);
    expect(tombstone.version, 3);
    expect(tombstone.deletedAt, isNotNull);

    final gone = await repository.getActivityById(offlineItem.id);
    expect(gone, isNull);
  });
}
