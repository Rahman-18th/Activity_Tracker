import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../data/datasources/remote/supabase_activity_data_source.dart';
import '../../../../domain/repositories/remote_activity_data_source.dart';
import '../../../../domain/services/sync_service.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../auth/providers/auth_notifier.dart';
import '../../settings/providers/settings_notifier.dart';

final remoteActivityDataSourceProvider =
    Provider<RemoteActivityDataSource?>((ref) {
  if (!SupabaseConfig.isConfigured) {
    return null;
  }
  return SupabaseActivityDataSource(Supabase.instance.client);
});

class SyncUiState {
  final bool isSyncing;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final String? statusMessage;
  final String? errorMessage;

  const SyncUiState({
    this.isSyncing = false,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.statusMessage,
    this.errorMessage,
  });

  SyncUiState copyWith({
    bool? isSyncing,
    int? pendingCount,
    DateTime? lastSyncedAt,
    bool clearLastSyncedAt = false,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SyncUiState(
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt:
          clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final syncControllerProvider =
    NotifierProvider<SyncController, SyncUiState>(SyncController.new);

class SyncController extends Notifier<SyncUiState> {
  @override
  SyncUiState build() {
    Future<void>.microtask(refreshStats);
    return const SyncUiState();
  }

  Future<void> refreshStats() async {
    final localStore = ref.read(driftActivityRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final user = ref.read(authStateProvider).user;

    final pending = await localStore.getPendingSyncActivities();
    DateTime? lastSyncedAt;
    if (user != null) {
      final raw = await settingsRepo.getSetting('last_synced_at_${user.id}');
      lastSyncedAt = raw == null ? null : DateTime.tryParse(raw)?.toUtc();
    }

    if (!ref.mounted) {
      return;
    }
    state = state.copyWith(
      pendingCount: pending.length,
      lastSyncedAt: lastSyncedAt,
      clearLastSyncedAt: lastSyncedAt == null,
    );
  }

  Future<SyncResult?> syncNow() async {
    final authState = ref.read(authStateProvider);
    final remoteDataSource = ref.read(remoteActivityDataSourceProvider);
    if (!authState.isAuthenticated || remoteDataSource == null) {
      state = state.copyWith(
        errorMessage:
            'Masuk ke akun Supabase terlebih dahulu untuk sinkronisasi.',
        clearStatus: true,
      );
      return null;
    }

    final localStore = ref.read(driftActivityRepositoryProvider);
    final settingsRepo = ref.read(settingsRepositoryProvider);
    final service = SyncService(
      localStore: localStore,
      remoteDataSource: remoteDataSource,
      settingsRepository: settingsRepo,
      userId: authState.user!.id,
    );

    state = state.copyWith(
      isSyncing: true,
      clearStatus: true,
      clearError: true,
    );

    final result = await service.syncNow();
    final pendingAfter = await localStore.getPendingSyncActivities();
    ref.invalidate(activityNotifierProvider);

    if (!ref.mounted) {
      return result;
    }

    state = state.copyWith(
      isSyncing: false,
      pendingCount: pendingAfter.length,
      lastSyncedAt: result.lastSyncedAt ?? state.lastSyncedAt,
      statusMessage: result.hasErrors
          ? null
          : 'Sync selesai (↑${result.pushedCount}, ↓${result.pulledCount})',
      errorMessage: result.errorMessage,
      clearStatus: result.hasErrors,
      clearError: !result.hasErrors,
    );
    return result;
  }
}
