import 'dart:io';

import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_tracking_repository.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('DriftTrackingRepository menyimpan sesi, titik rute, dan cascade delete',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftTrackingRepository(db);
    addTearDown(db.close);

    final startedAt = DateTime.utc(2026, 12, 26, 6, 0);
    final session = TrackingSession(
      id: 'trk-1',
      title: 'Lari Pagi',
      status: TrackingStatus.completed,
      startedAt: startedAt,
      endedAt: startedAt.add(const Duration(minutes: 20)),
      elapsedSeconds: 1200,
      distanceMeters: 2500.5,
      steps: 3200,
      elevationGainMeters: 18.4,
      currentElevationMeters: 42.0,
      updatedAt: startedAt.add(const Duration(minutes: 20)),
    );

    await repo.saveSession(session);
    await repo.addRoutePoint(
      session.id,
      RoutePoint(
        latitude: -6.2000,
        longitude: 106.8000,
        altitudeMeters: 30.0,
        accuracyMeters: 5.0,
        timestamp: startedAt,
      ),
    );
    await repo.addRoutePoint(
      session.id,
      RoutePoint(
        latitude: -6.2010,
        longitude: 106.8000,
        altitudeMeters: 35.0,
        accuracyMeters: 6.0,
        timestamp: startedAt.add(const Duration(seconds: 30)),
      ),
    );

    final all = await repo.getSessions();
    expect(all.length, 1);
    expect(all.first.title, 'Lari Pagi');
    expect(all.first.distanceMeters, 2500.5);
    expect(all.first.steps, 3200);

    final detailed = await repo.getSessionWithPoints('trk-1');
    expect(detailed?.points.length, 2);
    expect(detailed?.points.first.latitude, -6.2000);
    expect(detailed?.points.last.altitudeMeters, 35.0);

    // Regresi SQLite: saveSession berulang (update jarak/finish) tidak boleh
    // menghapus route_points karena ON DELETE CASCADE dari insertOrReplace.
    await repo.saveSession(
      session.copyWith(
        distanceMeters: 3000.0,
        steps: 3800,
        updatedAt: startedAt.add(const Duration(minutes: 30)),
      ),
    );
    final afterUpdate = await repo.getSessionWithPoints('trk-1');
    expect(afterUpdate?.distanceMeters, 3000.0);
    expect(afterUpdate?.points.length, 2);

    await repo.deleteSession('trk-1');
    expect(await repo.getSessions(), isEmpty);
    expect(await db.trackingDao.getPointsForSession('trk-1'), isEmpty);
  });

  test('migrasi skema v5 ke v6 membuat tabel tracking_sessions dan route_points',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_mig_v5_');
    final dbFile = File(p.join(tempDir.path, 'legacy_v5.sqlite'));

    try {
      final legacyExecutor = NativeDatabase(
        dbFile,
        setup: (rawDb) {
          rawDb.execute('''
            CREATE TABLE activities (
              id TEXT NOT NULL PRIMARY KEY,
              name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 100),
              duration_minutes INTEGER NOT NULL CHECK (duration_minutes BETWEEN 1 AND 1440),
              is_done INTEGER NOT NULL DEFAULT 0 CHECK (is_done IN (0, 1)),
              status TEXT NOT NULL DEFAULT 'planned',
              actual_duration_minutes INTEGER,
              started_at INTEGER,
              elapsed_seconds INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL,
              scheduled_at INTEGER,
              hourly_reminder INTEGER NOT NULL DEFAULT 0,
              energy_level TEXT NOT NULL DEFAULT 'medium',
              remote_id TEXT,
              version INTEGER NOT NULL DEFAULT 1,
              sync_status TEXT NOT NULL DEFAULT 'synced',
              updated_at INTEGER,
              deleted_at INTEGER
            );
          ''');
          rawDb.execute('''
            CREATE TABLE app_settings (
              key TEXT NOT NULL PRIMARY KEY,
              value TEXT NOT NULL
            );
          ''');
          rawDb.execute(
            "INSERT INTO activities (id, name, duration_minutes, created_at, updated_at) VALUES ('v5-1', 'Data V5', 30, 1766653200, 1766653200);",
          );
          rawDb.execute('PRAGMA user_version = 5;');
        },
      );

      final migratedDb = AppDatabase(legacyExecutor);
      final activities = await migratedDb.activityDao.getAllActivities();
      final sessions = await migratedDb.trackingDao.getAllSessions();
      await migratedDb.close();

      expect(activities.length, 1);
      expect(activities.first.id, 'v5-1');
      expect(sessions, isEmpty);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
