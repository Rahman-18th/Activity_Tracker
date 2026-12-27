import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/repositories/remote_activity_data_source.dart';

class SupabaseActivityDataSource implements RemoteActivityDataSource {
  static const String tableName = 'activities';

  final SupabaseClient _client;

  SupabaseActivityDataSource(this._client);

  Map<String, dynamic> _toRow({
    required String userId,
    required Activity activity,
  }) {
    return {
      if (activity.remoteId != null) 'remote_id': activity.remoteId,
      'local_id': activity.id,
      'user_id': userId,
      'name': activity.name,
      'duration_minutes': activity.durationMinutes,
      'actual_duration_minutes': activity.actualDurationMinutes,
      'status': activity.status.name,
      'is_done': activity.isDone,
      'started_at': activity.startedAt?.toUtc().toIso8601String(),
      'elapsed_seconds': activity.elapsedSeconds,
      'version': activity.version,
      'created_at': activity.createdAt.toUtc().toIso8601String(),
      'scheduled_at': activity.scheduledAt?.toUtc().toIso8601String(),
      'hourly_reminder': activity.hourlyReminder,
      'energy_level': activity.energyLevel.name,
      'defer_count': activity.deferCount,
      'updated_at': activity.updatedAt.toUtc().toIso8601String(),
      'deleted_at': activity.deletedAt?.toUtc().toIso8601String(),
    };
  }

  Activity _fromRow(Map<String, dynamic> row) {
    final statusRaw = row['status'] as String?;
    final isDoneRaw = (row['is_done'] as bool?) ?? false;
    final startedAtRaw = row['started_at'] as String?;
    final createdAtRaw = row['created_at'] as String;
    final scheduledAtRaw = row['scheduled_at'] as String?;
    final hourlyReminderRaw = (row['hourly_reminder'] as bool?) ?? false;
    final updatedAtRaw = row['updated_at'] as String?;
    final deletedAtRaw = row['deleted_at'] as String?;

    final parsedCreatedAt = DateTime.parse(createdAtRaw).toLocal();
    final parsedUpdatedAt = updatedAtRaw != null
        ? DateTime.parse(updatedAtRaw).toUtc()
        : parsedCreatedAt.toUtc();

    return Activity(
      id: row['local_id'] as String,
      name: row['name'] as String,
      durationMinutes: row['duration_minutes'] as int,
      status: ActivityStatus.fromNameOrFallback(
        statusRaw,
        isDoneFallback: isDoneRaw,
      ),
      actualDurationMinutes: row['actual_duration_minutes'] as int?,
      startedAt:
          startedAtRaw != null ? DateTime.parse(startedAtRaw).toLocal() : null,
      elapsedSeconds: (row['elapsed_seconds'] as int?) ?? 0,
      createdAt: parsedCreatedAt,
      scheduledAt: scheduledAtRaw != null
          ? DateTime.parse(scheduledAtRaw).toLocal()
          : null,
      hourlyReminder: hourlyReminderRaw,
      energyLevel: EnergyLevel.fromNameOrFallback(row['energy_level'] as String?),
      deferCount: (row['defer_count'] as int?) ?? 0,
      remoteId: row['remote_id'] as String?,
      version: (row['version'] as int?) ?? 1,
      syncStatus: SyncStatus.synced,
      updatedAt: parsedUpdatedAt,
      deletedAt:
          deletedAtRaw != null ? DateTime.parse(deletedAtRaw).toUtc() : null,
    );
  }

  @override
  Future<Activity> upsertActivity({
    required String userId,
    required Activity activity,
  }) async {
    final response = await _client
        .from(tableName)
        .upsert(
          _toRow(userId: userId, activity: activity),
          onConflict: 'user_id,local_id',
        )
        .select()
        .single();

    return _fromRow(response);
  }

  @override
  Future<List<Activity>> fetchChangesSince({
    required String userId,
    DateTime? sinceUtc,
  }) async {
    var query = _client.from(tableName).select().eq('user_id', userId);
    if (sinceUtc != null) {
      query = query.gte('updated_at', sinceUtc.toUtc().toIso8601String());
    }

    final rows = await query.order('updated_at', ascending: true);
    return rows.map(_fromRow).toList();
  }
}
