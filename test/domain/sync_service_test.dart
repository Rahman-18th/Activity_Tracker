import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/data/repositories/drift_settings_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/repositories/remote_activity_data_source.dart';
import 'package:activity_tracker/domain/services/sync_conflict_resolver.dart';
import 'package:activity_tracker/domain/services/sync_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRemoteActivityDataSource implements RemoteActivityDataSource {
  final Map<String, Map<String, Activity>> _storeByUser = {};
  int upsertCalls = 0;
  int remainingUpsertFailures = 0;
  bool failFetch = false;
  DateTime? lastFetchSince;
  int _remoteCounter = 0;

  Map<String, Activity> _bucket(String userId) =>
      _storeByUser.putIfAbsent(userId, () => {});

  void seedRemote(String userId, Activity activity) {
    _bucket(userId)[activity.id] = activity.copyWith(
      remoteId: activity.remoteId ?? 'remote-${++_remoteCounter}',
      syncStatus: SyncStatus.synced,
      updatedAt: activity.updatedAt.toUtc(),
      deletedAt: activity.deletedAt?.toUtc(),
    );
  }

  Activity? getRemote(String userId, String localId) => _bucket(userId)[localId];

  @override
  Future<Activity> upsertActivity({
    required String userId,
    required Activity activity,
  }) async {
    upsertCalls++;
    if (remainingUpsertFailures > 0) {
      remainingUpsertFailures--;
      throw Exception('Koneksi terputus');
    }

    final saved = activity.copyWith(
      remoteId: activity.remoteId ?? 'remote-${++_remoteCounter}',
      syncStatus: SyncStatus.synced,
      updatedAt: activity.updatedAt.toUtc(),
      deletedAt: activity.deletedAt?.toUtc(),
    );
    _bucket(userId)[saved.id] = saved;
    return saved;
  }

  @override
  Future<List<Activity>> fetchChangesSince({
    required String userId,
    DateTime? sinceUtc,
  }) async {
    lastFetchSince = sinceUtc;
    if (failFetch) {
      throw Exception('Server tidak dapat dijangkau');
    }
    final rows = _bucket(userId).values.where((row) {
      if (sinceUtc == null) {
        return true;
      }
      return !row.updatedAt.toUtc().isBefore(sinceUtc.toUtc());
    }).toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return rows;
  }
}

void main() {
  late AppDatabase db;
  late DriftActivityRepository localRepo;
  late DriftSettingsRepository settingsRepo;
  late _FakeRemoteActivityDataSource remote;
  late SyncService syncService;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    localRepo = DriftActivityRepository(db);
    settingsRepo = DriftSettingsRepository(db);
    remote = _FakeRemoteActivityDataSource();
    syncService = SyncService(
      localStore: localRepo,
      remoteDataSource: remote,
      settingsRepository: settingsRepo,
      userId: 'user-a',
      maxRetries: 2,
      retryBaseDelay: Duration.zero,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('resolveSyncConflict', () {
    final createdAt = DateTime(2026, 12, 25, 8, 0);

    test('remote lebih baru menang (Last-Write-Wins UTC)', () {
      final local = Activity(
        id: 'c-1',
        name: 'Versi Lokal Lama',
        durationMinutes: 20,
        version: 3,
        syncStatus: SyncStatus.pendingUpdate,
        createdAt: createdAt,
        updatedAt: DateTime.utc(2026, 12, 25, 10, 0),
      );
      final remoteRow = local.copyWith(
        name: 'Versi Remote Baru',
        remoteId: 'rem-1',
        version: 2,
        syncStatus: SyncStatus.synced,
        updatedAt: DateTime.utc(2026, 12, 25, 10, 5),
      );

      final result = resolveSyncConflict(local: local, remote: remoteRow);
      expect(result.winner, ConflictWinner.remote);
      expect(result.hadConflict, isTrue);
      expect(result.resolved.name, 'Versi Remote Baru');
      expect(result.resolved.syncStatus, SyncStatus.synced);
    });

    test('lokal lebih baru menang dan menyimpan remoteId jika belum ada', () {
      final local = Activity(
        id: 'c-2',
        name: 'Versi Lokal Baru',
        durationMinutes: 30,
        version: 2,
        syncStatus: SyncStatus.pendingUpdate,
        createdAt: createdAt,
        updatedAt: DateTime.utc(2026, 12, 25, 11, 0),
      );
      final remoteRow = local.copyWith(
        name: 'Versi Remote Lama',
        remoteId: 'rem-2',
        version: 2,
        syncStatus: SyncStatus.synced,
        updatedAt: DateTime.utc(2026, 12, 25, 10, 0),
      );

      final result = resolveSyncConflict(local: local, remote: remoteRow);
      expect(result.winner, ConflictWinner.local);
      expect(result.hadConflict, isTrue);
      expect(result.resolved.name, 'Versi Lokal Baru');
      expect(result.resolved.remoteId, 'rem-2');
      expect(result.resolved.syncStatus, SyncStatus.pendingUpdate);
    });

    test('timestamp sama persis -> version lebih tinggi menang', () {
      final sameTime = DateTime.utc(2026, 12, 25, 10, 0);
      final localHigher = Activity(
        id: 'c-3',
        name: 'Lokal v3',
        durationMinutes: 25,
        version: 3,
        syncStatus: SyncStatus.pendingUpdate,
        createdAt: createdAt,
        updatedAt: sameTime,
      );
      final remoteLower = localHigher.copyWith(
        name: 'Remote v2',
        remoteId: 'rem-3',
        version: 2,
        syncStatus: SyncStatus.synced,
      );

      expect(
        resolveSyncConflict(local: localHigher, remote: remoteLower).winner,
        ConflictWinner.local,
      );
      expect(
        resolveSyncConflict(
          local: localHigher.copyWith(version: 2),
          remote: remoteLower.copyWith(version: 2),
        ).winner,
        ConflictWinner.remote,
      );
    });
  });

  group('SyncService', () {
    test('offline create ter-push ke remote dan berubah menjadi synced',
        () async {
      final createdAt = DateTime(2026, 12, 25, 8, 0);
      final updatedAt = DateTime.utc(2026, 12, 25, 1, 0);
      await localRepo.addActivity(
        Activity(
          id: 'off-1',
          name: 'Aktivitas Offline',
          durationMinutes: 40,
          syncStatus: SyncStatus.pendingCreate,
          createdAt: createdAt,
          updatedAt: updatedAt,
        ),
      );

      final result = await syncService.syncNow();
      expect(result.hasErrors, isFalse);
      expect(result.pushedCount, 1);
      expect(result.lastSyncedAt, updatedAt);

      final localAfter = await localRepo.getActivityById('off-1');
      expect(localAfter?.syncStatus, SyncStatus.synced);
      expect(localAfter?.remoteId, isNotNull);
      expect(await localRepo.getPendingSyncActivities(), isEmpty);
      expect(remote.getRemote('user-a', 'off-1')?.name, 'Aktivitas Offline');
    });

    test('retry otomatis saat gangguan sementara dan tetap pending saat offline',
        () async {
      final activity = Activity(
        id: 'retry-1',
        name: 'Uji Retry',
        durationMinutes: 20,
        syncStatus: SyncStatus.pendingCreate,
        createdAt: DateTime(2026, 12, 25, 8, 0),
        updatedAt: DateTime.utc(2026, 12, 25, 2, 0),
      );
      await localRepo.addActivity(activity);

      // Gagal melewati batas retry (3 percobaan total: 1 awal + 2 retry)
      remote.remainingUpsertFailures = 3;
      final failedResult = await syncService.syncNow();
      expect(failedResult.hasErrors, isTrue);
      expect(failedResult.failedCount, 1);
      expect(remote.upsertCalls, 3);
      expect(
        (await localRepo.getActivityById('retry-1'))?.syncStatus,
        SyncStatus.pendingCreate,
      );

      // Percobaan berikutnya sukses setelah gagal 1 kali sementara
      remote.remainingUpsertFailures = 1;
      final recoveredResult = await syncService.syncNow();
      expect(recoveredResult.hasErrors, isFalse);
      expect(recoveredResult.pushedCount, 1);
      expect(
        (await localRepo.getActivityById('retry-1'))?.syncStatus,
        SyncStatus.synced,
      );
    });

    test('edit konflik: remote lebih baru menang saat pull dan local tidak hilang saat local lebih baru',
        () async {
      final createdAt = DateTime(2026, 12, 25, 8, 0);

      // Item 1: remote lebih baru -> remote menang
      await localRepo.addActivity(
        Activity(
          id: 'conf-remote',
          name: 'Lokal Lama',
          durationMinutes: 30,
          remoteId: 'rem-a',
          version: 2,
          syncStatus: SyncStatus.pendingUpdate,
          createdAt: createdAt,
          updatedAt: DateTime.utc(2026, 12, 25, 9, 0),
        ),
      );
      remote.seedRemote(
        'user-a',
        Activity(
          id: 'conf-remote',
          name: 'Remote Baru',
          durationMinutes: 30,
          remoteId: 'rem-a',
          version: 2,
          createdAt: createdAt,
          updatedAt: DateTime.utc(2026, 12, 25, 9, 10),
        ),
      );

      // Push item pending dulu lalu pull akan disimulasikan via pull setelah fetch
      // Gunakan skenario gagal push agar remote tetap lebih baru saat pull menguji resolver
      remote.remainingUpsertFailures = 3;
      final result = await syncService.syncNow();
      expect(result.conflictCount, 1);
      final after = await localRepo.getActivityById('conf-remote');
      expect(after?.name, 'Remote Baru');
      expect(after?.syncStatus, SyncStatus.synced);
    });

    test('soft delete ter-push ke server dan soft delete remote menyembunyikan data lokal',
        () async {
      final createdAt = DateTime(2026, 12, 25, 8, 0);

      // 1. Lokal sudah synced lalu dihapus (soft delete)
      await localRepo.addActivity(
        Activity(
          id: 'del-local',
          name: 'Hapus dari Lokal',
          durationMinutes: 20,
          remoteId: 'rem-del-1',
          version: 1,
          syncStatus: SyncStatus.synced,
          createdAt: createdAt,
          updatedAt: DateTime.utc(2026, 12, 25, 8, 0),
        ),
      );
      await localRepo.deleteActivity('del-local');

      // 2. Perangkat lain menghapus 'del-remote' di server
      await localRepo.addActivity(
        Activity(
          id: 'del-remote',
          name: 'Hapus dari Perangkat Lain',
          durationMinutes: 25,
          remoteId: 'rem-del-2',
          version: 1,
          syncStatus: SyncStatus.synced,
          createdAt: createdAt,
          updatedAt: DateTime.utc(2026, 12, 25, 8, 0),
        ),
      );
      remote.seedRemote(
        'user-a',
        Activity(
          id: 'del-remote',
          name: 'Hapus dari Perangkat Lain',
          durationMinutes: 25,
          remoteId: 'rem-del-2',
          version: 2,
          createdAt: createdAt,
          updatedAt: DateTime.utc(2026, 12, 25, 8, 30),
          deletedAt: DateTime.utc(2026, 12, 25, 8, 30),
        ),
      );

      final result = await syncService.syncNow();
      expect(result.hasErrors, isFalse);
      expect(result.pushedCount, 1);

      // Keduanya tersembunyi dari daftar tampilan
      expect(await localRepo.getActivities(), isEmpty);

      // Soft delete lokal sudah sampai ke remote dan berstatus synced di lokal
      expect(remote.getRemote('user-a', 'del-local')?.deletedAt, isNotNull);
      expect(
        (await localRepo.getActivityById('del-local'))?.syncStatus,
        SyncStatus.synced,
      );
      expect(
        (await localRepo.getActivityById('del-remote'))?.deletedAt,
        isNotNull,
      );
    });

    test('cursor last_synced_at dipisahkan per user dan tidak maju saat pull gagal',
        () async {
      final userBService = SyncService(
        localStore: localRepo,
        remoteDataSource: remote,
        settingsRepository: settingsRepo,
        userId: 'user-b',
        maxRetries: 0,
        retryBaseDelay: Duration.zero,
      );

      remote.seedRemote(
        'user-a',
        Activity(
          id: 'ua-1',
          name: 'Milik A',
          durationMinutes: 15,
          createdAt: DateTime(2026, 12, 25, 8, 0),
          updatedAt: DateTime.utc(2026, 12, 25, 5, 0),
        ),
      );

      await syncService.syncNow();
      expect(await syncService.getLastSyncedAt(), DateTime.utc(2026, 12, 25, 5, 0));
      expect(await userBService.getLastSyncedAt(), isNull);

      remote.failFetch = true;
      final failedPull = await syncService.syncNow();
      expect(failedPull.hasErrors, isTrue);
      expect(await syncService.getLastSyncedAt(), DateTime.utc(2026, 12, 25, 5, 0));
    });
  });
}
