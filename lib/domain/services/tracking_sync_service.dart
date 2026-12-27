import '../entities/activity.dart';
import '../entities/tracking_session.dart';
import '../repositories/remote_tracking_data_source.dart';
import '../repositories/settings_repository.dart';
import '../repositories/tracking_repository.dart';

class TrackingSyncResult {
  final int pushedCount;
  final int pulledCount;
  final int failedCount;
  final String? errorMessage;

  const TrackingSyncResult({
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.failedCount = 0,
    this.errorMessage,
  });

  bool get hasErrors => failedCount > 0 || errorMessage != null;
}

class TrackingSyncService {
  final TrackingRepository localRepository;
  final RemoteTrackingDataSource remoteDataSource;
  final SettingsRepository settingsRepository;
  final String userId;

  const TrackingSyncService({
    required this.localRepository,
    required this.remoteDataSource,
    required this.settingsRepository,
    required this.userId,
  });

  String get cursorSettingKey => 'last_tracking_synced_at_$userId';

  Future<DateTime?> getLastSyncedAt() async {
    final raw = await settingsRepository.getSetting(cursorSettingKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  Future<TrackingSyncResult> syncNow() async {
    var pushedCount = 0;
    var pulledCount = 0;
    var failedCount = 0;
    String? errorMessage;

    final previousCursor = await getLastSyncedAt();
    var nextCursor = previousCursor;

    // 1. Push sesi tracking selesai yang masih pending (beserta encoded polyline)
    final allLocal = await localRepository.getSessions();
    final pending = allLocal
        .where(
          (s) =>
              s.status == TrackingStatus.completed &&
              s.syncStatus != SyncStatus.synced,
        )
        .toList();

    for (final session in pending) {
      try {
        final fullSession =
            await localRepository.getSessionWithPoints(session.id) ?? session;
        final saved = await remoteDataSource.upsertSession(
          userId: userId,
          session: fullSession,
        );
        await localRepository.saveSession(
          saved.copyWith(
            syncStatus: SyncStatus.synced,
            updatedAt: saved.updatedAt.toUtc(),
          ),
        );
        pushedCount++;
      } catch (e) {
        failedCount++;
        errorMessage ??= 'Sebagian sesi tracking gagal diunggah: $e';
      }
    }

    // 2. Pull sesi tracking delta dari Supabase
    try {
      final remoteSessions = await remoteDataSource.fetchSessionsSince(
        userId: userId,
        sinceUtc: previousCursor,
      );

      for (final remote in remoteSessions) {
        final remoteUpdatedUtc = remote.updatedAt.toUtc();
        if (nextCursor == null || remoteUpdatedUtc.isAfter(nextCursor)) {
          nextCursor = remoteUpdatedUtc;
        }

        final existing = await localRepository.getSessionWithPoints(remote.id);
        if (existing == null) {
          await localRepository.saveSession(
            remote.copyWith(
              syncStatus: SyncStatus.synced,
              updatedAt: remoteUpdatedUtc,
            ),
          );
          for (final point in remote.points) {
            await localRepository.addRoutePoint(remote.id, point);
          }
          pulledCount++;
        } else if (existing.syncStatus == SyncStatus.synced ||
            remoteUpdatedUtc.isAfter(existing.updatedAt.toUtc())) {
          await localRepository.saveSession(
            remote.copyWith(
              syncStatus: SyncStatus.synced,
              updatedAt: remoteUpdatedUtc,
            ),
          );
          if (existing.points.isEmpty && remote.points.isNotEmpty) {
            for (final point in remote.points) {
              await localRepository.addRoutePoint(remote.id, point);
            }
          }
          pulledCount++;
        }
      }

      if (nextCursor != null) {
        await settingsRepository.setSetting(
          cursorSettingKey,
          nextCursor.toUtc().toIso8601String(),
        );
      }
    } catch (e) {
      errorMessage ??= 'Gagal mengambil sesi tracking dari server: $e';
    }

    return TrackingSyncResult(
      pushedCount: pushedCount,
      pulledCount: pulledCount,
      failedCount: failedCount,
      errorMessage: errorMessage,
    );
  }
}
