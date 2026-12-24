import 'dart:io';

import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:drift/drift.dart';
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
      test('melakukan insert, read, update, dan delete aktivitas', () async {
        final createdAt = DateTime(2026, 12, 25, 8, 0);

        await db.activityDao.insertActivity(
          ActivitiesCompanion.insert(
            id: 'act-1',
            name: 'Belajar Drift',
            durationMinutes: 45,
            createdAt: createdAt,
          ),
        );

        var rows = await db.activityDao.getAllActivities();
        expect(rows.length, 1);
        expect(rows.first.id, 'act-1');
        expect(rows.first.name, 'Belajar Drift');
        expect(rows.first.durationMinutes, 45);
        expect(rows.first.isDone, false);
        expect(rows.first.createdAt, createdAt);

        final updated = await db.activityDao.updateActivity(
          rows.first.copyWith(name: 'Belajar Drift Lanjut', isDone: true),
        );
        expect(updated, true);

        rows = await db.activityDao.getAllActivities();
        expect(rows.first.name, 'Belajar Drift Lanjut');
        expect(rows.first.isDone, true);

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
            createdAt: createdAt,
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

    group('AppSettings', () {
      test('menyimpan dan memperbarui nilai pengaturan', () async {
        await db.into(db.appSettings).insert(
              AppSettingsCompanion.insert(key: 'theme_mode', value: 'dark'),
            );

        var setting = await (db.select(db.appSettings)
              ..where((tbl) => tbl.key.equals('theme_mode')))
            .getSingle();
        expect(setting.value, 'dark');

        await db.into(db.appSettings).insert(
              AppSettingsCompanion.insert(key: 'theme_mode', value: 'light'),
              mode: InsertMode.insertOrReplace,
            );

        setting = await (db.select(db.appSettings)
              ..where((tbl) => tbl.key.equals('theme_mode')))
            .getSingle();
        expect(setting.value, 'light');
      });
    });
  });

  test('data aktivitas bertahan setelah database ditutup dan dibuka ulang',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('activity_tracker_');
    final dbFile = File(p.join(tempDir.path, 'test_persist.sqlite'));
    final createdAt = DateTime(2026, 12, 25, 7, 30);

    try {
      final firstSession = AppDatabase(NativeDatabase(dbFile));
      await firstSession.activityDao.insertActivity(
        ActivitiesCompanion.insert(
          id: 'persist-1',
          name: 'Olahraga Pagi',
          durationMinutes: 40,
          isDone: const Value(true),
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
      expect(rows.first.createdAt, createdAt);
    } finally {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    }
  });
}
