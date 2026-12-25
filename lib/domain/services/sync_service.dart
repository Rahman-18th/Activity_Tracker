import '../entities/activity.dart';
import '../repositories/activity_sync_local_store.dart';
import '../repositories/remote_activity_data_source.dart';
import '../repositories/settings_repository.dart';
import 'sync_conflict_resolver.dart';

class SyncResult {
  final int pushedCount;
  final int pulledCount;
  final int conflictCount;
  final int failedCount;
  final DateTime? lastSyncedAt;
  final String? errorMessage;
  final bool skipped;

  const SyncResult({
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.conflictCount = 0,
    this.failedCount = 0,
    this.lastSyncedAt,
    this.errorMessage,
    this.skipped = false,
  });

  bool get hasErrors => failedCount > 0 || errorMessage != null;
}

class SyncService {
  final ActivitySyncLocalStore localStore;
  final RemoteActivityDataSource remoteDataSource;
  final SettingsRepository settingsRepository;
  final String userId;
  final int maxRetries;
  final Duration retryBaseDelay;

  bool _isSyncing = false;

  SyncService({
    required this.localStore,
    required this.remoteDataSource,
    required this.settingsRepository,
    required this.userId,
    this.maxRetries = 2,
    this.retryBaseDelay = const Duration(milliseconds: 250),
  });

  String get cursorSettingKey => 'last_synced_at_$userId';

  Future<DateTime?> getLastSyncedAt() async {
    final raw = await settingsRepository.getSetting(cursorSettingKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  Future<T> _withRetry<T>(Future<T> Function() action) async {
    Object? lastError;
    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        return await action();
      } catch (error) {
        lastError = error;
        if (attempt < maxRetries && retryBaseDelay > Duration.zero) {
          final delay = retryBaseDelay * (1 << attempt);
          await Future<void>.delayed(delay);
        }
      }
    }
    Error.throwWithStackTrace(
      lastError ?? StateError('Sinkronisasi gagal tanpa detail error.'),
      StackTrace.current,
    );
  }

  Future<SyncResult> syncNow() async {
    if (_isSyncing) {
      return const SyncResult(skipped: true);
    }
    _isSyncing = true;

    var pushedCount = 0;
    var pulledCount = 0;
    var conflictCount = 0;
    var failedCount = 0;
    String? errorMessage;

    final previousCursor = await getLastSyncedAt();
    var nextCursor = previousCursor;

    try {
      // 1. PUSH perubahan lokal pending terlebih dahulu
      final pendingItems = await localStore.getPendingSyncActivities();
      for (final item in pendingItems) {
        try {
          final remoteSaved = await _withRetry(
            () => remoteDataSource.upsertActivity(
              userId: userId,
              activity: item,
            ),
          );

          // Pastikan user tidak mengedit item ini saat request push berjalan.
          final latestLocal = await localStore.getActivityById(item.id);
          if (latestLocal != null && latestLocal.version == item.version) {
            await localStore.saveSyncedActivity(
              remoteSaved.copyWith(
                syncStatus: SyncStatus.synced,
                updatedAt: remoteSaved.updatedAt.toUtc(),
                deletedAt: remoteSaved.deletedAt?.toUtc(),
              ),
            );
          } else if (latestLocal != null &&
              latestLocal.remoteId == null &&
              remoteSaved.remoteId != null) {
            await localStore.updateSyncMetadata(
              latestLocal.copyWith(remoteId: remoteSaved.remoteId),
            );
          }

          pushedCount++;
        } catch (error) {
          failedCount++;
          errorMessage ??= 'Sebagian perubahan gagal diunggah: $error';
        }
      }

      // 2. PULL delta perubahan dari Supabase berdasarkan cursor UTC
      try {
        final remoteChanges = await _withRetry(
          () => remoteDataSource.fetchChangesSince(
            userId: userId,
            sinceUtc: previousCursor,
          ),
        );

        for (final remote in remoteChanges) {
          final remoteUpdatedUtc = remote.updatedAt.toUtc();
          if (nextCursor == null || remoteUpdatedUtc.isAfter(nextCursor)) {
            nextCursor = remoteUpdatedUtc;
          }

          final local = await localStore.getActivityById(remote.id);
          if (local == null) {
            await localStore.saveSyncedActivity(
              remote.copyWith(
                syncStatus: SyncStatus.synced,
                updatedAt: remoteUpdatedUtc,
                deletedAt: remote.deletedAt?.toUtc(),
              ),
            );
            pulledCount++;
            continue;
          }

          final resolution = resolveSyncConflict(local: local, remote: remote);
          if (resolution.hadConflict) {
            conflictCount++;
          }

          if (resolution.winner == ConflictWinner.remote) {
            await localStore.saveSyncedActivity(resolution.resolved);
            pulledCount++;
          } else if (resolution.resolved != local) {
            await localStore.updateSyncMetadata(resolution.resolved);
          }
        }

        if (nextCursor != null) {
          await settingsRepository.setSetting(
            cursorSettingKey,
            nextCursor.toUtc().toIso8601String(),
          );
        }
      } catch (error) {
        errorMessage ??= 'Gagal mengambil pembaruan dari server: $error';
      }

      return SyncResult(
        pushedCount: pushedCount,
        pulledCount: pulledCount,
        conflictCount: conflictCount,
        failedCount: failedCount,
        lastSyncedAt: nextCursor,
        errorMessage: errorMessage,
      );
    } finally {
      _isSyncing = false;
    }
  }
}
