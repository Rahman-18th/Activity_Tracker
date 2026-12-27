import 'dart:io';

import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('In-memory database', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    group('ActivityDao', () {
      test('melakukan insert, read, update, dan delete aktivitas lengkap',
          () async {
        final createdAt = DateTime(2026, 12, 25, 8, 0);
        final startedAt = DateTime(2026, 12, 25, 8, 5);

        await db.activityDao.insertActivity(
          ActivitiesCompanion.insert(
            id: 'act-1',
            name: 'Belajar Drift',
            durationMinutes: 45,
            status: const Value('inProgress'),
            startedAt: Value(startedAt),
            elapsedSeconds: const Value(120),
            createdAt: createdAt,
          ),
        );

        var rows = await db.activityDao.getAllActivities();
        expect(rows.length, 1);
        expect(rows.first.id, 'act-1');
        expect(rows.first.name, 'Belajar Drift');
        expect(rows.first.durationMinutes, 45);
        expect(rows.first.isDone, false);
        expect(rows.first.status, 'inProgress');
        expect(rows.first.startedAt, startedAt);
        expect(rows.first.elapsedSeconds, 120);
        expect(rows.first.actualDurationMinutes, isNull);
        expect(rows.first.createdAt, createdAt);

        final updated = await db.activityDao.updateActivity(
          rows.first.copyWith(
            name: 'Belajar Drift Lanjut',
            isDone: true,
            status: 'done',
            actualDurationMinutes: const Value(42),
            startedAt: const Value(null),
            elapsedSeconds: 2520,
          ),
        );
        expect(updated, true);

        rows = await db.activityDao.getAllActivities();
        expect(rows.first.name, 'Belajar Drift Lanjut');
        expect(rows.first.isDone, true);
        expect(rows.first.status, 'done');
        expect(rows.first.actualDurationMinutes, 42);
        expect(rows.first.startedAt, isNull);
        expect(rows.first.elapsedSeconds, 2520);

        final deletedCount = await db.activityDao.deleteActivity('act-1');
        expect(deletedCount, 1);
        expect(await db.activityDao.getAllActivities(), isEmpty);
      });

      test('mengurutkan aktivitas berdasarkan createdAt ascending', () async {
        final later = DateTime(2026, 12, 25, 10, 0);
        final earlier = DateTime(2026, 12, 25, 8, 0);

        await db.activityDao.insertActivity(
          ActivitiesCompanion.insert(
            id: 'act-2',
            name: 'Kedua',
            durationMinutes: 20,
            createdAt: later,
          ),
        );
        await db.activityDao.insertActivity(
          ActivitiesCompanion.insert(
            id: 'act-1',
            name: 'Pertama',
            durationMinutes: 15,
            createdAt: earlier,
          ),
        );

        final rows = await db.activityDao.getAllActivities();
        expect(rows.map((e) => e.id).toList(), ['act-1', 'act-2']);
      });

      test('watchAllActivities memancarkan perubahan secara reaktif', () async {
        final createdAt = DateTime(2026, 12, 25, 9, 0);
        final events = <List<ActivityEntry>>[];
        final sub = db.activityDao.watchAllActivities().listen(events.add);

        await pumpEventQueue();
        expect(events.last, isEmpty);

        await db.activityDao.insertActivity(
          ActivitiesCompanion.insert(
            id: 'stream-1',
            name: 'Uji Stream',
            durationMinutes: 30,
            createdAt: createdAt,
          ),
        );
        await pumpEventQueue();
        expect(events.last.length, 1);
        expect(events.last.first.isDone, false);

        await db.activityDao.updateActivity(
          ActivityEntry(
            id: 'stream-1',
            name: 'Uji Stream',
            durationMinutes: 30,
            isDone: true,
            status: 'done',
            elapsedSeconds: 0,
            createdAt: createdAt,
            hourlyReminder: false,
            energyLevel: 'medium',
            deferCount: 0,
            version: 1,
            syncStatus: 'synced',
          ),
        );
        await pumpEventQueue();
        expect(events.last.length, 1);
        expect(events.last.first.isDone, true);

        await db.activityDao.deleteActivity('stream-1');
        await pumpEventQueue();
        expect(events.last, isEmpty);

        await sub.cancel();
      });

      test('menolak data yang melanggar constraint nama dan durasi', () async {
        final now = DateTime(2026, 12, 25, 9, 0);

        await expectLater(
          db.activityDao.insertActivity(
            ActivitiesCompanion.insert(
              id: 'bad-name',
              name: '',
              durationMinutes: 30,
              createdAt: now,
            ),
          ),
          throwsA(isA<InvalidDataException>()),
        );

        await expectLater(
          db.activityDao.insertActivity(
            ActivitiesCompanion.insert(
              id: 'bad-duration-low',
              name: 'Valid',
              durationMinutes: 0,
              createdAt: now,
            ),
          ),
          throwsA(isA<SqliteException>()),
        );

        await expectLater(
          db.activityDao.insertActivity(
            ActivitiesCompanion.insert(
              id: 'bad-duration-high',
              name: 'Valid',
              durationMinutes: 1441,
              createdAt: now,
            ),
          ),
          throwsA(isA<SqliteException>()),
        );
      });
    });

    group('SettingsDao', () {
      test('menyimpan, memperbarui, dan memantau nilai pengaturan', () async {
        expect(await db.settingsDao.getSetting('theme_mode'), isNull);

        final events = <String?>[];
        final sub = db.settingsDao.watchSetting('theme_mode').listen(events.add);
        await pumpEventQueue();
        expect(events.last, isNull);

        await db.settingsDao.setSetting('theme_mode', 'dark');
        await pumpEventQueue();
        expect(await db.settingsDao.getSetting('theme_mode'), 'dark');
        expect(events.last, 'dark');

        await db.settingsDao.setSetting('theme_mode', 'light');
        await pumpEventQueue();
        expect(await db.settingsDao.getSetting('theme_mode'), 'light');
        expect(events.last, 'light');

        await sub.cancel();
      });
    });
  });

  test('data aktivitas bertahan setelah database ditutup dan dibuka ulang',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_tracker_');
    final dbFile = File(p.join(tempDir.path, 'test_persist.sqlite'));
    final createdAt = DateTime(2026, 12, 25, 7, 30);
    final startedAt = DateTime(2026, 12, 25, 7, 35);

    try {
      final firstSession = AppDatabase(NativeDatabase(dbFile));
      await firstSession.activityDao.insertActivity(
        ActivitiesCompanion.insert(
          id: 'persist-1',
          name: 'Olahraga Pagi',
          durationMinutes: 40,
          isDone: const Value(true),
          status: const Value('done'),
          actualDurationMinutes: const Value(38),
          startedAt: Value(startedAt),
          elapsedSeconds: const Value(2280),
          createdAt: createdAt,
        ),
      );
      await firstSession.close();

      final secondSession = AppDatabase(NativeDatabase(dbFile));
      final rows = await secondSession.activityDao.getAllActivities();
      await secondSession.close();

      expect(rows.length, 1);
      expect(rows.first.id, 'persist-1');
      expect(rows.first.name, 'Olahraga Pagi');
      expect(rows.first.durationMinutes, 40);
      expect(rows.first.isDone, true);
      expect(rows.first.status, 'done');
      expect(rows.first.actualDurationMinutes, 38);
      expect(rows.first.startedAt, startedAt);
      expect(rows.first.elapsedSeconds, 2280);
      expect(rows.first.createdAt, createdAt);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('migrasi skema v1 ke v2 mempertahankan data dan memetakan is_done',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_mig_');
    final dbFile = File(p.join(tempDir.path, 'legacy_v1.sqlite'));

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
              created_at INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE app_settings (
              key TEXT NOT NULL PRIMARY KEY,
              value TEXT NOT NULL
            );
          ''');
          rawDb.execute(
            "INSERT INTO activities (id, name, duration_minutes, is_done, created_at) VALUES ('v1-done', 'Selesai V1', 20, 1, 1766649600);",
          );
          rawDb.execute(
            "INSERT INTO activities (id, name, duration_minutes, is_done, created_at) VALUES ('v1-open', 'Aktif V1', 30, 0, 1766653200);",
          );
          rawDb.execute('PRAGMA user_version = 1;');
        },
      );

      final migratedDb = AppDatabase(legacyExecutor);
      final rows = await migratedDb.activityDao.getAllActivities();
      await migratedDb.close();

      expect(rows.length, 2);
      final doneRow = rows.firstWhere((r) => r.id == 'v1-done');
      final openRow = rows.firstWhere((r) => r.id == 'v1-open');

      expect(doneRow.status, 'done');
      expect(doneRow.isDone, true);
      expect(doneRow.actualDurationMinutes, isNull);
      expect(doneRow.startedAt, isNull);
      expect(doneRow.elapsedSeconds, 0);

      expect(openRow.status, 'planned');
      expect(openRow.isDone, false);
      expect(openRow.elapsedSeconds, 0);
      expect(doneRow.version, 1);
      expect(doneRow.syncStatus, 'synced');
      expect(doneRow.updatedAt, doneRow.createdAt);
      expect(doneRow.deletedAt, isNull);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('migrasi skema v2 ke v3 menambahkan kolom sync dan mengisi updated_at',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_mig_v2_');
    final dbFile = File(p.join(tempDir.path, 'legacy_v2.sqlite'));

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
              created_at INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE app_settings (
              key TEXT NOT NULL PRIMARY KEY,
              value TEXT NOT NULL
            );
          ''');
          rawDb.execute(
            "INSERT INTO activities (id, name, duration_minutes, is_done, status, created_at) VALUES ('v2-1', 'Data V2', 45, 0, 'inProgress', 1766653200);",
          );
          rawDb.execute('PRAGMA user_version = 2;');
        },
      );

      final migratedDb = AppDatabase(legacyExecutor);
      final rows = await migratedDb.activityDao.getAllActivities();
      await migratedDb.close();

      expect(rows.length, 1);
      expect(rows.first.id, 'v2-1');
      expect(rows.first.status, 'inProgress');
      expect(rows.first.remoteId, isNull);
      expect(rows.first.version, 1);
      expect(rows.first.syncStatus, 'synced');
      expect(rows.first.updatedAt, rows.first.createdAt);
      expect(rows.first.deletedAt, isNull);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('query tampilan menyembunyikan soft-delete tetapi pending tetap terbaca',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final now = DateTime.utc(2026, 12, 25, 10, 0);

    await db.activityDao.insertActivity(
      ActivitiesCompanion.insert(
        id: 'alive-1',
        name: 'Masih Aktif',
        durationMinutes: 20,
        createdAt: now,
        syncStatus: const Value('synced'),
        updatedAt: Value(now),
      ),
    );
    await db.activityDao.insertActivity(
      ActivitiesCompanion.insert(
        id: 'del-1',
        name: 'Terhapus Soft',
        durationMinutes: 20,
        createdAt: now,
        syncStatus: const Value('pendingDelete'),
        updatedAt: Value(now),
        deletedAt: Value(now),
      ),
    );

    final visible = await db.activityDao.getAllActivities();
    final pending = await db.activityDao.getPendingSyncActivities();
    final softDeleted = await db.activityDao.getActivityById('del-1');
    await db.close();

    expect(visible.map((e) => e.id).toList(), ['alive-1']);
    expect(pending.map((e) => e.id).toList(), ['del-1']);
    expect(softDeleted?.deletedAt, isNotNull);
  });

  test('migrasi skema v3 ke v4 menambahkan kolom energy_level default medium',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_mig_v3_');
    final dbFile = File(p.join(tempDir.path, 'legacy_v3.sqlite'));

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
            "INSERT INTO activities (id, name, duration_minutes, is_done, status, created_at, updated_at) VALUES ('v3-1', 'Data V3', 30, 0, 'planned', 1766653200, 1766653200);",
          );
          rawDb.execute('PRAGMA user_version = 3;');
        },
      );

      final migratedDb = AppDatabase(legacyExecutor);
      final rows = await migratedDb.activityDao.getAllActivities();
      await migratedDb.close();

      expect(rows.length, 1);
      expect(rows.first.id, 'v3-1');
      expect(rows.first.energyLevel, 'medium');
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('migrasi skema v4 ke v5 menambahkan scheduled_at dan hourly_reminder',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_mig_v4_');
    final dbFile = File(p.join(tempDir.path, 'legacy_v4.sqlite'));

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
            "INSERT INTO activities (id, name, duration_minutes, is_done, status, created_at, energy_level, updated_at) VALUES ('v4-1', 'Data V4', 40, 0, 'planned', 1766653200, 'high', 1766653200);",
          );
          rawDb.execute('PRAGMA user_version = 4;');
        },
      );

      final migratedDb = AppDatabase(legacyExecutor);
      final rows = await migratedDb.activityDao.getAllActivities();
      await migratedDb.close();

      expect(rows.length, 1);
      expect(rows.first.id, 'v4-1');
      expect(rows.first.energyLevel, 'high');
      expect(rows.first.scheduledAt, isNull);
      expect(rows.first.hourlyReminder, false);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });

  test('migrasi skema v6 ke v7 menambahkan kolom defer_count default 0',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_mig_v6_');
    final dbFile = File(p.join(tempDir.path, 'legacy_v6.sqlite'));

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
          rawDb.execute('''
            CREATE TABLE tracking_sessions (
              id TEXT NOT NULL PRIMARY KEY,
              title TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'completed',
              started_at INTEGER NOT NULL,
              ended_at INTEGER,
              elapsed_seconds INTEGER NOT NULL DEFAULT 0,
              distance_meters REAL NOT NULL DEFAULT 0.0,
              steps INTEGER NOT NULL DEFAULT 0,
              elevation_gain_meters REAL NOT NULL DEFAULT 0.0,
              current_elevation_meters REAL,
              remote_id TEXT,
              sync_status TEXT NOT NULL DEFAULT 'pendingCreate',
              updated_at INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            CREATE TABLE route_points (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              session_id TEXT NOT NULL REFERENCES tracking_sessions(id) ON DELETE CASCADE,
              latitude REAL NOT NULL,
              longitude REAL NOT NULL,
              altitude_meters REAL,
              accuracy_meters REAL,
              speed_mps REAL,
              timestamp INTEGER NOT NULL
            );
          ''');
          rawDb.execute(
            "INSERT INTO activities (id, name, duration_minutes, created_at, updated_at) VALUES ('v6-1', 'Data V6', 35, 1766653200, 1766653200);",
          );
          rawDb.execute('PRAGMA user_version = 6;');
        },
      );

      final migratedDb = AppDatabase(legacyExecutor);
      final rows = await migratedDb.activityDao.getAllActivities();
      await migratedDb.close();

      expect(rows.length, 1);
      expect(rows.first.id, 'v6-1');
      expect(rows.first.deferCount, 0);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
