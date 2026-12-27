import 'dart:math' as math;

import '../entities/tracking_session.dart';

class StepBaselineTracker {
  int? _lastSensorTotal;
  int _accumulatedSteps = 0;

  int get totalSessionSteps => _accumulatedSteps;

  void reset({int initialAccumulated = 0}) {
    _lastSensorTotal = null;
    _accumulatedSteps = initialAccumulated < 0 ? 0 : initialAccumulated;
  }

  /// Menghitung langkah baru dari sensor kumulatif perangkat.
  /// Aman terhadap kasus reboot HP ketika nilai sensor kembali lebih kecil.
  int addReading(int sensorTotalSteps) {
    if (sensorTotalSteps < 0) {
      return _accumulatedSteps;
    }
    final previous = _lastSensorTotal;
    _lastSensorTotal = sensorTotalSteps;
    if (previous == null) {
      return _accumulatedSteps;
    }
    if (sensorTotalSteps >= previous) {
      _accumulatedSteps += sensorTotalSteps - previous;
    } else {
      // Sensor di-reset oleh OS (misal perangkat sempat reboot).
      _accumulatedSteps += sensorTotalSteps;
    }
    return _accumulatedSteps;
  }
}

class TrackingMetricsService {
  static const double earthRadiusMeters = 6371000.0;
  static const double defaultMinDistanceMeters = 3.0;
  static const double defaultMaxAccuracyMeters = 25.0;

  static double _degToRad(double degrees) => degrees * (math.pi / 180.0);

  static double haversineDistanceMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final rLat1 = _degToRad(lat1);
    final rLat2 = _degToRad(lat2);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) *
            math.cos(rLat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static bool shouldAcceptPoint({
    required RoutePoint? previous,
    required RoutePoint candidate,
    double minDistanceMeters = defaultMinDistanceMeters,
    double maxAccuracyMeters = defaultMaxAccuracyMeters,
  }) {
    final accuracy = candidate.accuracyMeters;
    if (accuracy != null && accuracy > maxAccuracyMeters) {
      return false;
    }
    if (previous == null) {
      return true;
    }
    final distance = haversineDistanceMeters(
      lat1: previous.latitude,
      lon1: previous.longitude,
      lat2: candidate.latitude,
      lon2: candidate.longitude,
    );
    return distance >= minDistanceMeters;
  }

  static double computeTotalDistanceMeters(List<RoutePoint> points) {
    if (points.length < 2) {
      return 0.0;
    }
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += haversineDistanceMeters(
        lat1: points[i - 1].latitude,
        lon1: points[i - 1].longitude,
        lat2: points[i].latitude,
        lon2: points[i].longitude,
      );
    }
    return total;
  }

  static double? computePaceSecondsPerKm({
    required double distanceMeters,
    required int elapsedSeconds,
  }) {
    if (distanceMeters < 10.0 || elapsedSeconds <= 0) {
      return null;
    }
    return elapsedSeconds / (distanceMeters / 1000.0);
  }

  static String formatDistanceKm(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    return '${(meters / 1000.0).toStringAsFixed(2)} km';
  }

  static String formatPace(double? secondsPerKm) {
    if (secondsPerKm == null || !secondsPerKm.isFinite || secondsPerKm <= 0) {
      return '--:--';
    }
    final totalSeconds = secondsPerKm.round();
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }
}
