import 'activity.dart';

enum TrackingStatus {
  active,
  paused,
  completed;

  String get label {
    switch (this) {
      case TrackingStatus.active:
        return 'Aktif';
      case TrackingStatus.paused:
        return 'Dijeda';
      case TrackingStatus.completed:
        return 'Selesai';
    }
  }

  static TrackingStatus fromNameOrFallback(String? value) {
    if (value != null) {
      for (final status in TrackingStatus.values) {
        if (status.name == value) {
          return status;
        }
      }
    }
    return TrackingStatus.completed;
  }
}

class RoutePoint {
  final double latitude;
  final double longitude;
  final double? altitudeMeters;
  final double? accuracyMeters;
  final double? speedMps;
  final DateTime timestamp;

  const RoutePoint({
    required this.latitude,
    required this.longitude,
    this.altitudeMeters,
    this.accuracyMeters,
    this.speedMps,
    required this.timestamp,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoutePoint &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude &&
          altitudeMeters == other.altitudeMeters &&
          accuracyMeters == other.accuracyMeters &&
          speedMps == other.speedMps &&
          timestamp == other.timestamp;

  @override
  int get hashCode => Object.hash(
        latitude,
        longitude,
        altitudeMeters,
        accuracyMeters,
        speedMps,
        timestamp,
      );
}

class TrackingSession {
  static const int maxTitleLength = 100;

  final String id;
  final String title;
  final TrackingStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int elapsedSeconds;
  final double distanceMeters;
  final int steps;
  final double elevationGainMeters;
  final double? currentElevationMeters;
  final List<RoutePoint> points;
  final String? remoteId;
  final SyncStatus syncStatus;
  final DateTime updatedAt;

  const TrackingSession({
    required this.id,
    required this.title,
    this.status = TrackingStatus.active,
    required this.startedAt,
    this.endedAt,
    this.elapsedSeconds = 0,
    this.distanceMeters = 0.0,
    this.steps = 0,
    this.elevationGainMeters = 0.0,
    this.currentElevationMeters,
    this.points = const [],
    this.remoteId,
    this.syncStatus = SyncStatus.pendingCreate,
    required this.updatedAt,
  });

  TrackingSession copyWith({
    String? id,
    String? title,
    TrackingStatus? status,
    DateTime? startedAt,
    DateTime? endedAt,
    bool clearEndedAt = false,
    int? elapsedSeconds,
    double? distanceMeters,
    int? steps,
    double? elevationGainMeters,
    double? currentElevationMeters,
    bool clearCurrentElevation = false,
    List<RoutePoint>? points,
    String? remoteId,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return TrackingSession(
      id: id ?? this.id,
      title: title ?? this.title,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      steps: steps ?? this.steps,
      elevationGainMeters: elevationGainMeters ?? this.elevationGainMeters,
      currentElevationMeters: clearCurrentElevation
          ? null
          : (currentElevationMeters ?? this.currentElevationMeters),
      points: points ?? this.points,
      remoteId: remoteId ?? this.remoteId,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
