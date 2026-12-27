import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../domain/entities/activity.dart';
import '../../../domain/entities/tracking_session.dart';
import '../../../domain/repositories/remote_tracking_data_source.dart';
import '../../../domain/services/polyline_codec.dart';

class SupabaseTrackingDataSource implements RemoteTrackingDataSource {
  static const String tableName = 'tracking_sessions';

  final SupabaseClient _client;

  SupabaseTrackingDataSource(this._client);

  Map<String, dynamic> _toRow({
    required String userId,
    required TrackingSession session,
  }) {
    return {
      if (session.remoteId != null) 'remote_id': session.remoteId,
      'local_id': session.id,
      'user_id': userId,
      'title': session.title,
      'status': session.status.name,
      'started_at': session.startedAt.toUtc().toIso8601String(),
      'ended_at': session.endedAt?.toUtc().toIso8601String(),
      'elapsed_seconds': session.elapsedSeconds,
      'distance_meters': session.distanceMeters,
      'steps': session.steps,
      'elevation_gain_meters': session.elevationGainMeters,
      'current_elevation_meters': session.currentElevationMeters,
      'encoded_polyline': PolylineCodec.encode(session.points),
      'updated_at': session.updatedAt.toUtc().toIso8601String(),
    };
  }

  TrackingSession _fromRow(Map<String, dynamic> row) {
    final startedAt = DateTime.parse(row['started_at'] as String).toUtc();
    final endedAtRaw = row['ended_at'] as String?;
    final updatedAtRaw = row['updated_at'] as String?;
    final encoded = (row['encoded_polyline'] as String?) ?? '';

    return TrackingSession(
      id: row['local_id'] as String,
      title: row['title'] as String,
      status: TrackingStatus.fromNameOrFallback(row['status'] as String?),
      startedAt: startedAt,
      endedAt: endedAtRaw != null ? DateTime.parse(endedAtRaw).toUtc() : null,
      elapsedSeconds: (row['elapsed_seconds'] as int?) ?? 0,
      distanceMeters: (row['distance_meters'] as num?)?.toDouble() ?? 0.0,
      steps: (row['steps'] as int?) ?? 0,
      elevationGainMeters:
          (row['elevation_gain_meters'] as num?)?.toDouble() ?? 0.0,
      currentElevationMeters:
          (row['current_elevation_meters'] as num?)?.toDouble(),
      points: PolylineCodec.decode(encoded, baseTimestamp: startedAt),
      remoteId: row['remote_id'] as String?,
      syncStatus: SyncStatus.synced,
      updatedAt: updatedAtRaw != null
          ? DateTime.parse(updatedAtRaw).toUtc()
          : startedAt,
    );
  }

  @override
  Future<TrackingSession> upsertSession({
    required String userId,
    required TrackingSession session,
  }) async {
    final response = await _client
        .from(tableName)
        .upsert(
          _toRow(userId: userId, session: session),
          onConflict: 'user_id,local_id',
        )
        .select()
        .single();

    return _fromRow(response);
  }

  @override
  Future<List<TrackingSession>> fetchSessionsSince({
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
