import '../entities/activity.dart';

enum ConflictWinner { local, remote }

class ConflictResolution {
  final ConflictWinner winner;
  final Activity resolved;
  final bool hadConflict;

  const ConflictResolution({
    required this.winner,
    required this.resolved,
    required this.hadConflict,
  });
}

ConflictResolution resolveSyncConflict({
  required Activity local,
  required Activity remote,
}) {
  final normalizedRemote = remote.copyWith(
    syncStatus: SyncStatus.synced,
    updatedAt: remote.updatedAt.toUtc(),
    deletedAt: remote.deletedAt?.toUtc(),
  );

  // Jika tidak ada perubahan lokal yang pending, remote selalu diterima.
  if (local.syncStatus == SyncStatus.synced) {
    return ConflictResolution(
      winner: ConflictWinner.remote,
      resolved: normalizedRemote,
      hadConflict: false,
    );
  }

  final localUpdatedUtc = local.updatedAt.toUtc();
  final remoteUpdatedUtc = normalizedRemote.updatedAt.toUtc();

  if (remoteUpdatedUtc.isAfter(localUpdatedUtc)) {
    return ConflictResolution(
      winner: ConflictWinner.remote,
      resolved: normalizedRemote,
      hadConflict: true,
    );
  }

  if (localUpdatedUtc.isAfter(remoteUpdatedUtc)) {
    final keptLocal = local.remoteId == null && normalizedRemote.remoteId != null
        ? local.copyWith(remoteId: normalizedRemote.remoteId)
        : local;
    return ConflictResolution(
      winner: ConflictWinner.local,
      resolved: keptLocal,
      hadConflict: true,
    );
  }

  // Timestamp UTC sama persis -> bandingkan version.
  if (local.version > normalizedRemote.version) {
    final keptLocal = local.remoteId == null && normalizedRemote.remoteId != null
        ? local.copyWith(remoteId: normalizedRemote.remoteId)
        : local;
    return ConflictResolution(
      winner: ConflictWinner.local,
      resolved: keptLocal,
      hadConflict: true,
    );
  }

  // Version remote lebih tinggi atau seri -> remote menang (deterministik).
  return ConflictResolution(
    winner: ConflictWinner.remote,
    resolved: normalizedRemote,
    hadConflict: true,
  );
}
