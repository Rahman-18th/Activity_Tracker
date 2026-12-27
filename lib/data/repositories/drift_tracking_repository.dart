import 'package:drift/drift.dart' as drift;
import '../../domain/entities/activity.dart';
import '../../domain/entities/tracking_session.dart';
import '../../domain/repositories/tracking_repository.dart';
import '../datasources/local/app_database.dart';

class DriftTrackingRepository implements TrackingRepository {
  final AppDatabase _db;

  DriftTrackingRepository(this._db);

  RoutePoint _pointToDomain(RoutePointEntry row) {
    return RoutePoint(
      latitude: row.latitude,
      longitude: row.longitude,
      altitudeMeters: row.altitudeMeters,
      accuracyMeters: row.accuracyMeters,
      speedMps: row.speedMps,
      timestamp: row.timestamp.toUtc(),
    );
  }

  TrackingSession _sessionToDomain(
    TrackingSessionEntry row, {
    List<RoutePoint> points = const [],
  }) {
    return TrackingSession(
      id: row.id,
      title: row.title,
      status: TrackingStatus.fromNameOrFallback(row.status),
      startedAt: row.startedAt.toUtc(),
      endedAt: row.endedAt?.toUtc(),
      elapsedSeconds: row.elapsedSeconds,
      distanceMeters: row.distanceMeters,
      steps: row.steps,
      elevationGainMeters: row.elevationGainMeters,
      currentElevationMeters: row.currentElevationMeters,
      points: points,
      remoteId: row.remoteId,
      syncStatus: SyncStatus.fromNameOrFallback(row.syncStatus),
      updatedAt: row.updatedAt.toUtc(),
    );
  }

  @override
  Future<List<TrackingSession>> getSessions() async {
    final rows = await _db.trackingDao.getAllSessions();
    return rows.map(_sessionToDomain).toList();
  }

  @override
  Stream<List<TrackingSession>> watchSessions() {
    return _db.trackingDao
        .watchAllSessions()
        .map((rows) => rows.map(_sessionToDomain).toList());
  }

  @override
  Future<TrackingSession?> getSessionWithPoints(String id) async {
    final row = await _db.trackingDao.getSessionById(id);
    if (row == null) {
      return null;
    }
    final pointRows = await _db.trackingDao.getPointsForSession(id);
    return _sessionToDomain(
      row,
      points: pointRows.map(_pointToDomain).toList(),
    );
  }

  @override
  Future<void> saveSession(TrackingSession session) async {
    await _db.trackingDao.upsertSession(
      TrackingSessionsCompanion.insert(
        id: session.id,
        title: session.title,
        status: drift.Value(session.status.name),
        startedAt: session.startedAt.toUtc(),
        endedAt: drift.Value(session.endedAt?.toUtc()),
        elapsedSeconds: drift.Value(session.elapsedSeconds),
        distanceMeters: drift.Value(session.distanceMeters),
        steps: drift.Value(session.steps),
        elevationGainMeters: drift.Value(session.elevationGainMeters),
        currentElevationMeters: drift.Value(session.currentElevationMeters),
        remoteId: drift.Value(session.remoteId),
        syncStatus: drift.Value(session.syncStatus.name),
        updatedAt: session.updatedAt.toUtc(),
      ),
    );
  }

  @override
  Future<void> addRoutePoint(String sessionId, RoutePoint point) async {
    await _db.trackingDao.insertRoutePoint(
      RoutePointsCompanion.insert(
        sessionId: sessionId,
        latitude: point.latitude,
        longitude: point.longitude,
        altitudeMeters: drift.Value(point.altitudeMeters),
        accuracyMeters: drift.Value(point.accuracyMeters),
        speedMps: drift.Value(point.speedMps),
        timestamp: point.timestamp.toUtc(),
      ),
    );
  }

  @override
  Future<void> deleteSession(String id) async {
    await _db.trackingDao.deleteSession(id);
  }
}
