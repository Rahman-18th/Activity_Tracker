import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:activity_tracker/domain/services/elevation_service.dart';
import 'package:activity_tracker/domain/services/polyline_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ElevationGainTracker', () {
    test('jitter GPS diam tidak menambah elevation gain', () {
      final tracker = ElevationGainTracker(
        windowSize: 5,
        gainThresholdMeters: 4.0,
      );

      final noisyFlat = [
        100.0,
        102.0,
        98.5,
        101.5,
        99.0,
        101.8,
        98.2,
        100.9,
        99.4,
        101.0,
      ];
      for (final alt in noisyFlat) {
        tracker.addAltitude(alt);
      }

      expect(tracker.totalGainMeters, 0.0);
      expect(ElevationGainTracker.formatElevationGain(0), '0 m');
    });

    test('tanjakan nyata dihitung dan lonjakan ekstrem GPS disaring', () {
      final tracker = ElevationGainTracker(
        windowSize: 3,
        gainThresholdMeters: 4.0,
        maxSpikeMeters: 60.0,
      );

      tracker.addAltitude(100.0);
      tracker.addAltitude(100.0);
      // Spike palsu +200 m wajib diabaikan
      tracker.addAltitude(300.0);
      expect(tracker.totalGainMeters, 0.0);

      // Tanjakan nyata ke 115 m
      for (final alt in [105.0, 110.0, 115.0, 115.0, 115.0]) {
        tracker.addAltitude(alt);
      }
      expect(tracker.totalGainMeters, closeTo(15.0, 0.5));
      expect(
        ElevationGainTracker.formatElevationGain(tracker.totalGainMeters),
        '+15 m',
      );
    });

    test('turun lalu naik lagi menghitung tanjakan kedua dengan akurat', () {
      final tracker = ElevationGainTracker(
        windowSize: 1,
        gainThresholdMeters: 4.0,
      );

      tracker.addAltitude(100.0);
      tracker.addAltitude(110.0); // +10
      tracker.addAltitude(102.0); // turun -> anchor pindah ke 102
      tracker.addAltitude(112.0); // +10 lagi
      expect(tracker.totalGainMeters, closeTo(20.0, 0.01));
    });

    test('konversi tekanan barometer dan profil elevasi bekerja benar', () {
      expect(
        ElevationGainTracker.barometricAltitudeFromHpa(1013.25),
        closeTo(0.0, 0.1),
      );
      expect(
        ElevationGainTracker.barometricAltitudeFromHpa(950.0),
        greaterThan(500.0),
      );

      final t0 = DateTime.utc(2026, 12, 26, 6, 0);
      final profile = ElevationGainTracker.buildElevationProfile([
        RoutePoint(
          latitude: -6.2000,
          longitude: 106.8000,
          altitudeMeters: 10.0,
          timestamp: t0,
        ),
        RoutePoint(
          latitude: -6.2010,
          longitude: 106.8000,
          altitudeMeters: 20.0,
          timestamp: t0.add(const Duration(seconds: 10)),
        ),
      ]);
      expect(profile.length, 2);
      expect(profile.first.distanceMeters, 0.0);
      expect(profile.last.distanceMeters, closeTo(111.19, 1.0));
      expect(profile.last.elevationMeters, closeTo(15.0, 0.01));
    });
  });

  group('PolylineCodec', () {
    test('encode dan decode polyline mempertahankan koordinat dalam batas 1e-5',
        () {
      final t0 = DateTime.utc(2026, 12, 26, 7, 0);
      final original = [
        RoutePoint(latitude: -6.20881, longitude: 106.84560, timestamp: t0),
        RoutePoint(latitude: -6.20995, longitude: 106.84672, timestamp: t0),
        RoutePoint(latitude: -6.21120, longitude: 106.84810, timestamp: t0),
      ];

      final encoded = PolylineCodec.encode(original);
      expect(encoded, isNotEmpty);

      final decoded = PolylineCodec.decode(encoded, baseTimestamp: t0);
      expect(decoded.length, original.length);
      for (var i = 0; i < original.length; i++) {
        expect(decoded[i].latitude, closeTo(original[i].latitude, 0.00002));
        expect(decoded[i].longitude, closeTo(original[i].longitude, 0.00002));
      }

      expect(PolylineCodec.encode(const []), '');
      expect(PolylineCodec.decode(''), isEmpty);
    });
  });
}
