import '../entities/tracking_session.dart';

abstract class TrackingRepository {
  Future<List<TrackingSession>> getSessions();
  Stream<List<TrackingSession>> watchSessions();
  Future<TrackingSession?> getSessionWithPoints(String id);
  Future<void> saveSession(TrackingSession session);
  Future<void> addRoutePoint(String sessionId, RoutePoint point);
  Future<void> deleteSession(String id);
}
