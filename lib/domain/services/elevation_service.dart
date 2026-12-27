import 'dart:math' as math;

import '../entities/tracking_session.dart';
import 'tracking_metrics_service.dart';

class ElevationProfilePoint {
  final double distanceMeters;
  final double elevationMeters;

  const ElevationProfilePoint({
    required this.distanceMeters,
    required this.elevationMeters,
  });
}

/// Menghitung elevation gain secara stabil dari GPS altitude (atau barometer).
/// Menggunakan moving-average smoothing + deadband hysteresis agar jitter GPS
/// tidak menaikkan elevation gain saat perangkat diam.
class ElevationGainTracker {
  final int windowSize;
  final double gainThresholdMeters;
  final double maxSpikeMeters;

  final List<double> _window = [];
  double? _lastAcceptedRaw;
  double? _anchorElevation;
  double _totalGainMeters = 0.0;

  ElevationGainTracker({
    this.windowSize = 5,
    this.gainThresholdMeters = 4.0,
    this.maxSpikeMeters = 60.0,
  });

  double get totalGainMeters => _totalGainMeters;
  double? get smoothedElevationMeters =>
      _window.isEmpty ? null : _average(_window);

  double _average(List<double> values) {
    final sum = values.fold<double>(0.0, (acc, v) => acc + v);
    return sum / values.length;
  }

  void reset({double initialGainMeters = 0.0}) {
    _window.clear();
    _lastAcceptedRaw = null;
    _anchorElevation = null;
    _totalGainMeters = initialGainMeters < 0 ? 0.0 : initialGainMeters;
  }

  double addAltitude(double rawAltitudeMeters) {
    if (!rawAltitudeMeters.isFinite) {
      return _totalGainMeters;
    }

    // Saring lonjakan vertikal ekstrem dalam 1 pembacaan GPS.
    if (_lastAcceptedRaw != null &&
        (rawAltitudeMeters - _lastAcceptedRaw!).abs() > maxSpikeMeters) {
      return _totalGainMeters;
    }
    _lastAcceptedRaw = rawAltitudeMeters;

    _window.add(rawAltitudeMeters);
    if (_window.length > windowSize) {
      _window.removeAt(0);
    }

    final smoothed = _average(_window);
    if (_anchorElevation == null) {
      _anchorElevation = smoothed;
      return _totalGainMeters;
    }

    final delta = smoothed - _anchorElevation!;
    if (delta >= gainThresholdMeters) {
      _totalGainMeters += delta;
      _anchorElevation = smoothed;
    } else if (delta <= -gainThresholdMeters) {
      // Turunkan anchor saat benar-benar turun agar tanjakan berikutnya akurat.
      _anchorElevation = smoothed;
    }

    return _totalGainMeters;
  }

  /// Konversi tekanan barometer (hPa) menjadi estimasi ketinggian (meter).
  static double barometricAltitudeFromHpa(
    double pressureHpa, {
    double seaLevelHpa = 1013.25,
  }) {
    if (pressureHpa <= 0 || seaLevelHpa <= 0) {
      return 0.0;
    }
    return 44330.0 * (1.0 - math.pow(pressureHpa / seaLevelHpa, 0.1903));
  }

  static List<ElevationProfilePoint> buildElevationProfile(
    List<RoutePoint> points, {
    int windowSize = 5,
  }) {
    if (points.isEmpty) {
      return const [];
    }

    final result = <ElevationProfilePoint>[];
    final window = <double>[];
    var cumulativeDistance = 0.0;

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      if (i > 0) {
        cumulativeDistance += TrackingMetricsService.haversineDistanceMeters(
          lat1: points[i - 1].latitude,
          lon1: points[i - 1].longitude,
          lat2: point.latitude,
          lon2: point.longitude,
        );
      }

      final alt = point.altitudeMeters;
      if (alt == null || !alt.isFinite) {
        continue;
      }

      window.add(alt);
      if (window.length > windowSize) {
        window.removeAt(0);
      }
      final smoothed = window.reduce((a, b) => a + b) / window.length;
      result.add(
        ElevationProfilePoint(
          distanceMeters: cumulativeDistance,
          elevationMeters: smoothed,
        ),
      );
    }

    return result;
  }

  static String formatElevationGain(double meters) {
    final rounded = meters.round();
    return rounded > 0 ? '+$rounded m' : '0 m';
  }
}
