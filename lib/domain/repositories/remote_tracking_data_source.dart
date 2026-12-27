import '../entities/tracking_session.dart';

abstract class RemoteTrackingDataSource {
  Future<TrackingSession> upsertSession({
    required String userId,
    required TrackingSession session,
  });

  Future<List<TrackingSession>> fetchSessionsSince({
    required String userId,
    DateTime? sinceUtc,
  });
}
