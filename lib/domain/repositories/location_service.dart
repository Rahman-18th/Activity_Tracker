import '../entities/tracking_session.dart';

enum LocationAccessStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
}

abstract class LocationService {
  Future<LocationAccessStatus> ensurePermission();
  Future<RoutePoint?> getCurrentPoint();
  Stream<RoutePoint> watchPosition({int distanceFilterMeters = 5});
}
