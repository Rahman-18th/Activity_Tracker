import 'package:activity_tracker/activity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Activity model', () {
    test('membuat Activity valid dan memangkas spasi nama', () {
      final createdAt = DateTime(2026, 12, 23, 8, 0);
      final activity = Activity(
        id: 'act-1',
        name: '  Belajar Flutter  ',
        durationMinutes: 45,
        createdAt: createdAt,
      );

      expect(activity.id, 'act-1');
      expect(activity.name, 'Belajar Flutter');
      expect(activity.durationMinutes, 45);
      expect(activity.status, ActivityStatus.planned);
      expect(activity.isDone, isFalse);
      expect(activity.actualDurationMinutes, isNull);
      expect(activity.startedAt, isNull);
      expect(activity.elapsedSeconds, 0);
      expect(activity.createdAt, createdAt);
    });

    test('isDone: true tanpa status otomatis memakai ActivityStatus.done', () {
      final activity = Activity(
        id: 'act-done',
        name: 'Selesai',
        durationMinutes: 15,
        isDone: true,
      );

      expect(activity.status, ActivityStatus.done);
      expect(activity.isDone, isTrue);
    });

    test('melempar ArgumentError jika nama kosong atau hanya spasi', () {
      expect(
        () => Activity(name: '', durationMinutes: 10),
        throwsArgumentError,
      );
      expect(
        () => Activity(name: '   ', durationMinutes: 10),
        throwsArgumentError,
      );
    });

    test('melempar ArgumentError jika nama melebihi batas maksimal', () {
      final longName = 'a' * (Activity.maxNameLength + 1);
      expect(
        () => Activity(name: longName, durationMinutes: 10),
        throwsArgumentError,
      );
    });

    test('melempar ArgumentError jika durasi <= 0 atau > batas maksimal', () {
      expect(
        () => Activity(name: 'Lari', durationMinutes: 0),
        throwsArgumentError,
      );
      expect(
        () => Activity(name: 'Lari', durationMinutes: -5),
        throwsArgumentError,
      );
      expect(
        () => Activity(
          name: 'Lari',
          durationMinutes: Activity.maxDurationMinutes + 1,
        ),
        throwsArgumentError,
      );
    });

    test('melempar ArgumentError jika durasi aktual atau berjalan negatif', () {
      expect(
        () => Activity(
          name: 'Fokus',
          durationMinutes: 25,
          actualDurationMinutes: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => Activity(
          name: 'Fokus',
          durationMinutes: 25,
          elapsedSeconds: -5,
        ),
        throwsArgumentError,
      );
    });

    test('copyWith membuat salinan baru dan dapat menghapus field nullable', () {
      final createdAt = DateTime(2026, 12, 23, 8, 0);
      final startedAt = DateTime(2026, 12, 23, 8, 5);
      final original = Activity(
        id: 'act-1',
        name: 'Membaca',
        durationMinutes: 20,
        status: ActivityStatus.inProgress,
        actualDurationMinutes: 10,
        startedAt: startedAt,
        elapsedSeconds: 600,
        createdAt: createdAt,
      );

      final updated = original.copyWith(
        name: 'Membaca Buku',
        durationMinutes: 35,
        isDone: true,
        clearStartedAt: true,
        clearActualDurationMinutes: true,
      );

      expect(original.name, 'Membaca');
      expect(original.durationMinutes, 20);
      expect(original.status, ActivityStatus.inProgress);
      expect(original.isDone, isFalse);
      expect(original.startedAt, startedAt);
      expect(original.actualDurationMinutes, 10);

      expect(updated.id, original.id);
      expect(updated.createdAt, original.createdAt);
      expect(updated.name, 'Membaca Buku');
      expect(updated.durationMinutes, 35);
      expect(updated.status, ActivityStatus.done);
      expect(updated.isDone, isTrue);
      expect(updated.startedAt, isNull);
      expect(updated.actualDurationMinutes, isNull);
    });

    test('equality dan hashCode membandingkan seluruh properti', () {
      final createdAt = DateTime(2026, 12, 23, 8, 0);
      final startedAt = DateTime(2026, 12, 23, 8, 10);
      final a = Activity(
        id: 'act-1',
        name: 'Meditasi',
        durationMinutes: 15,
        status: ActivityStatus.inProgress,
        actualDurationMinutes: 5,
        startedAt: startedAt,
        elapsedSeconds: 300,
        createdAt: createdAt,
      );
      final b = Activity(
        id: 'act-1',
        name: 'Meditasi',
        durationMinutes: 15,
        status: ActivityStatus.inProgress,
        actualDurationMinutes: 5,
        startedAt: startedAt,
        elapsedSeconds: 300,
        createdAt: createdAt,
      );
      final c = a.copyWith(elapsedSeconds: 310);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('toJson dan fromJson melakukan round-trip secara akurat', () {
      final original = Activity(
        id: 'json-1',
        name: 'Coding',
        durationMinutes: 60,
        status: ActivityStatus.paused,
        actualDurationMinutes: 20,
        startedAt: DateTime(2026, 12, 25, 9, 0),
        elapsedSeconds: 1200,
        createdAt: DateTime(2026, 12, 25, 8, 30),
        remoteId: 'remote-uuid-1',
        version: 3,
        syncStatus: SyncStatus.pendingUpdate,
        updatedAt: DateTime.utc(2026, 12, 25, 2, 0),
        deletedAt: DateTime.utc(2026, 12, 25, 3, 0),
      );

      final parsed = Activity.fromJson(original.toJson());
      expect(parsed, equals(original));
    });

    test('validasi menolak version < 1 dan copyWith bisa hapus remoteId/deletedAt',
        () {
      expect(
        () => Activity(name: 'Invalid', durationMinutes: 10, version: 0),
        throwsArgumentError,
      );

      final original = Activity(
        id: 'sync-1',
        name: 'Sync Item',
        durationMinutes: 20,
        remoteId: 'rem-1',
        deletedAt: DateTime.utc(2026, 12, 25, 4, 0),
      );

      final cleared = original.copyWith(
        clearRemoteId: true,
        clearDeletedAt: true,
        syncStatus: SyncStatus.pendingCreate,
      );
      expect(cleared.remoteId, isNull);
      expect(cleared.deletedAt, isNull);
      expect(cleared.syncStatus, SyncStatus.pendingCreate);
    });
  });
}
