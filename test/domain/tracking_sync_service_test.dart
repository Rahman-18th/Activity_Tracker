import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_settings_repository.dart';
import 'package:activity_tracker/data/repositories/drift_tracking_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:activity_tracker/domain/repositories/remote_tracking_data_source.dart';
import 'package:activity_tracker/domain/services/polyline_codec.dart';
import 'package:activity_tracker/domain/services/tracking_sync_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRemoteTrackingDataSource implements RemoteTrackingDataSource {
  final Map<String, TrackingSession> store = {};
  final Map<String, String> encodedPolylines = {};
  bool failUpsert = false;

  @override
  Future<TrackingSession> upsertSession({
    required String userId,
    required TrackingSession session,
  }) async {
    if (failUpsert) {
      throw Exception('Offline');
    }
    encodedPolylines[session.id] = PolylineCodec.encode(session.points);
    final saved = session.copyWith(
      remoteId: session.remoteId ?? 'rem-${session.id}',
      syncStatus: SyncStatus.synced,
      updatedAt: session.updatedAt.toUtc(),
    );
    store[session.id] = saved;
    return saved;
  }

  @override
  Future<List<TrackingSession>> fetchSessionsSince({
    required String userId,
    DateTime? sinceUtc,
  }) async {
    return store.values.where((s) {
      if (sinceUtc == null) return true;
      return !s.updatedAt.toUtc().isBefore(sinceUtc.toUtc());
    }).toList();
  }
}

void main() {
  late AppDatabase db;
  late DriftTrackingRepository localRepo;
  late DriftSettingsRepository settingsRepo;
  late _FakeRemoteTrackingDataSource remote;
  late TrackingSyncService syncService;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    localRepo = DriftTrackingRepository(db);
    settingsRepo = DriftSettingsRepository(db);
    remote = _FakeRemoteTrackingDataSource();
    syncService = TrackingSyncService(
      localRepository: localRepo,
      remoteDataSource: remote,
      settingsRepository: settingsRepo,
      userId: 'user-a',
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('push sesi selesai mengompres polyline dan menandai synced', () async {
    final t0 = DateTime.utc(2026, 12, 26, 6, 0);
    final session = TrackingSession(
      id: 'ts-1',
      title: 'Lari Bukit',
      status: TrackingStatus.completed,
      startedAt: t0,
      endedAt: t0.add(const Duration(minutes: 30)),
      elapsedSeconds: 1800,
      distanceMeters: 4200,
      steps: 5100,
      elevationGainMeters: 48.0,
      syncStatus: SyncStatus.pendingCreate,
      updatedAt: t0.add(const Duration(minutes: 30)),
    );

    await localRepo.saveSession(session);
    await localRepo.addRoutePoint(
      session.id,
      RoutePoint(latitude: -6.2000, longitude: 106.8000, timestamp: t0),
    );
    await localRepo.addRoutePoint(
      session.id,
      RoutePoint(
        latitude: -6.2050,
        longitude: 106.8030,
        timestamp: t0.add(const Duration(minutes: 10)),
      ),
    );

    // Gagal saat offline -> tetap pending
    remote.failUpsert = true;
    final failed = await syncService.syncNow();
    expect(failed.hasErrors, isTrue);
    expect(
      (await localRepo.getSessionWithPoints('ts-1'))?.syncStatus,
      SyncStatus.pendingCreate,
    );

    // Online kembali -> sukses push + polyline terkompresi
    remote.failUpsert = false;
    final ok = await syncService.syncNow();
    expect(ok.hasErrors, isFalse);
    expect(ok.pushedCount, 1);
    expect(remote.encodedPolylines['ts-1'], isNotEmpty);

    final after = await localRepo.getSessionWithPoints('ts-1');
    expect(after?.syncStatus, SyncStatus.synced);
    expect(after?.remoteId, 'rem-ts-1');
  });

  test('pull sesi dari perangkat lain menyimpan ringkasan dan titik rute',
      () async {
    final t0 = DateTime.utc(2026, 12, 26, 8, 0);
    remote.store['ts-remote'] = TrackingSession(
      id: 'ts-remote',
      title: 'Dari HP Lain',
      status: TrackingStatus.completed,
      startedAt: t0,
      endedAt: t0.add(const Duration(minutes: 15)),
      elapsedSeconds: 900,
      distanceMeters: 1500,
      steps: 1900,
      elevationGainMeters: 12.0,
      points: [
        RoutePoint(latitude: -6.21, longitude: 106.81, timestamp: t0),
        RoutePoint(latitude: -6.22, longitude: 106.82, timestamp: t0),
      ],
      remoteId: 'rem-other',
      syncStatus: SyncStatus.synced,
      updatedAt: t0.add(const Duration(minutes: 15)),
    );

    final result = await syncService.syncNow();
    expect(result.hasErrors, isFalse);
    expect(result.pulledCount, 1);

    final pulled = await localRepo.getSessionWithPoints('ts-remote');
    expect(pulled?.title, 'Dari HP Lain');
    expect(pulled?.points.length, 2);
    expect(pulled?.elevationGainMeters, 12.0);
  });
}
