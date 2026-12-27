import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:activity_tracker/domain/services/tracking_metrics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TrackingMetricsService', () {
    final t0 = DateTime.utc(2026, 12, 26, 7, 0);

    test('haversineDistanceMeters menghitung jarak dengan akurat', () {
      final distance = TrackingMetricsService.haversineDistanceMeters(
        lat1: -6.2000,
        lon1: 106.8000,
        lat2: -6.2010,
        lon2: 106.8000,
      );
      // 0.001 derajat lintang ≈ 111.19 meter
      expect(distance, closeTo(111.19, 1.0));
    });

    test('shouldAcceptPoint menyaring akurasi buruk dan drift diam', () {
      final first = RoutePoint(
        latitude: -6.2000,
        longitude: 106.8000,
        accuracyMeters: 8,
        timestamp: t0,
      );
      final badAccuracy = RoutePoint(
        latitude: -6.2010,
        longitude: 106.8000,
        accuracyMeters: 40,
        timestamp: t0.add(const Duration(seconds: 2)),
      );
      final tooClose = RoutePoint(
        latitude: -6.200005,
        longitude: 106.8000,
        accuracyMeters: 5,
        timestamp: t0.add(const Duration(seconds: 3)),
      );
      final validNext = RoutePoint(
        latitude: -6.2001,
        longitude: 106.8000,
        accuracyMeters: 6,
        timestamp: t0.add(const Duration(seconds: 5)),
      );

      expect(
        TrackingMetricsService.shouldAcceptPoint(
          previous: null,
          candidate: first,
        ),
        isTrue,
      );
      expect(
        TrackingMetricsService.shouldAcceptPoint(
          previous: first,
          candidate: badAccuracy,
        ),
        isFalse,
      );
      expect(
        TrackingMetricsService.shouldAcceptPoint(
          previous: first,
          candidate: tooClose,
        ),
        isFalse,
      );
      expect(
        TrackingMetricsService.shouldAcceptPoint(
          previous: first,
          candidate: validNext,
        ),
        isTrue,
      );
    });

    test('computeTotalDistanceMeters, pace, dan formatter bekerja akurat', () {
      final points = [
        RoutePoint(latitude: -6.2000, longitude: 106.8000, timestamp: t0),
        RoutePoint(latitude: -6.2050, longitude: 106.8000, timestamp: t0),
        RoutePoint(latitude: -6.2100, longitude: 106.8000, timestamp: t0),
      ];
      final total = TrackingMetricsService.computeTotalDistanceMeters(points);
      expect(total, closeTo(1111.95, 5.0));

      final pace = TrackingMetricsService.computePaceSecondsPerKm(
        distanceMeters: 1000,
        elapsedSeconds: 360,
      );
      expect(pace, closeTo(360, 0.01));
      expect(TrackingMetricsService.formatPace(pace), '6:00');
      expect(TrackingMetricsService.formatPace(null), '--:--');
      expect(TrackingMetricsService.formatDistanceKm(450), '450 m');
      expect(TrackingMetricsService.formatDistanceKm(2345), '2.35 km');

      final speed = TrackingMetricsService.computeAverageSpeedKmh(
        distanceMeters: 3000,
        elapsedSeconds: 1800,
      );
      expect(speed, closeTo(6.0, 0.01));
      expect(TrackingMetricsService.formatSpeedKmh(speed), '6.0 km/j');
      expect(TrackingMetricsService.formatSpeedKmh(null), '--');

      expect(TrackingMetricsService.formatStoryDuration(5400), '1h 30m');
      expect(TrackingMetricsService.formatStoryDuration(1455), '24m 15s');
      expect(TrackingMetricsService.formatStoryDuration(45), '45s');
    });

    test('projectRouteToUnitBox memetakan rute ke [0, 1] sambil menjaga rasio',
        () {
      final t = DateTime.utc(2026, 12, 27, 7, 0);
      final points = [
        RoutePoint(latitude: -6.2000, longitude: 106.8000, timestamp: t),
        RoutePoint(latitude: -6.2010, longitude: 106.8020, timestamp: t),
        RoutePoint(latitude: -6.2020, longitude: 106.8010, timestamp: t),
      ];
      final projected = TrackingMetricsService.projectRouteToUnitBox(points);
      expect(projected.length, 3);
      for (final p in projected) {
        expect(p.x, inInclusiveRange(0.0, 1.0));
        expect(p.y, inInclusiveRange(0.0, 1.0));
      }
      // Titik paling utara (lat tertinggi) harus berada lebih atas (y lebih kecil).
      expect(projected.first.y, lessThan(projected.last.y));
    });
  });

  group('StepBaselineTracker', () {
    test('menghitung selisih dari baseline, lanjut setelah jeda, dan tahan reboot',
        () {
      final tracker = StepBaselineTracker();

      // Pembacaan pertama menjadi baseline (0 langkah sesi)
      expect(tracker.addReading(1000), 0);
      expect(tracker.addReading(1045), 45);
      expect(tracker.addReading(1120), 120);

      // Lanjutkan setelah jeda (baseline baru dari 120 langkah tersimpan)
      tracker.reset(initialAccumulated: 120);
      expect(tracker.addReading(1500), 120);
      expect(tracker.addReading(1530), 150);

      // Simulasi perangkat reboot: sensor kembali dari 1530 ke 25
      expect(tracker.addReading(25), 175);
      expect(tracker.addReading(40), 190);
    });
  });
}
