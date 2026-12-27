import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../../domain/entities/tracking_session.dart';
import '../../../domain/repositories/location_service.dart';

class GeolocatorLocationService implements LocationService {
  RoutePoint _mapPosition(Position position) {
    return RoutePoint(
      latitude: position.latitude,
      longitude: position.longitude,
      altitudeMeters: position.altitude,
      accuracyMeters: position.accuracy,
      speedMps: position.speed >= 0 ? position.speed : null,
      timestamp: position.timestamp.toUtc(),
    );
  }

  @override
  Future<LocationAccessStatus> ensurePermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationAccessStatus.serviceDisabled;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return LocationAccessStatus.denied;
      }
      if (permission == LocationPermission.deniedForever) {
        return LocationAccessStatus.deniedForever;
      }
      return LocationAccessStatus.granted;
    } catch (_) {
      return LocationAccessStatus.serviceDisabled;
    }
  }

  @override
  Future<RoutePoint?> getCurrentPoint() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return _mapPosition(pos);
    } catch (_) {
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        return lastKnown == null ? null : _mapPosition(lastKnown);
      } catch (_) {
        return null;
      }
    }
  }

  @override
  Stream<RoutePoint> watchPosition({int distanceFilterMeters = 5}) {
    final LocationSettings settings;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: distanceFilterMeters,
        intervalDuration: const Duration(seconds: 2),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Tracking rute aktif',
          notificationText: 'Merekam jarak, rute, dan langkah perjalanan kamu.',
          enableWakeLock: true,
        ),
      );
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: distanceFilterMeters,
        activityType: ActivityType.fitness,
        allowBackgroundLocationUpdates: false,
      );
    } else {
      settings = LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: distanceFilterMeters,
      );
    }

    return Geolocator.getPositionStream(locationSettings: settings)
        .map(_mapPosition);
  }
}
