import '../entities/tracking_session.dart';

/// Google Encoded Polyline Algorithm (presisi 1e-5 derajat ~ 1.1 meter)
/// untuk mengompres rute GPS sebelum disimpan/dikirim ke Supabase.
class PolylineCodec {
  static String encode(List<RoutePoint> points) {
    if (points.isEmpty) {
      return '';
    }

    final buffer = StringBuffer();
    var lastLat = 0;
    var lastLng = 0;

    for (final point in points) {
      final lat = (point.latitude * 1e5).round();
      final lng = (point.longitude * 1e5).round();

      _encodeValue(lat - lastLat, buffer);
      _encodeValue(lng - lastLng, buffer);

      lastLat = lat;
      lastLng = lng;
    }

    return buffer.toString();
  }

  static void _encodeValue(int value, StringBuffer buffer) {
    var v = value < 0 ? ~(value << 1) : (value << 1);
    while (v >= 0x20) {
      buffer.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    buffer.writeCharCode(v + 63);
  }

  static List<RoutePoint> decode(
    String encoded, {
    DateTime? baseTimestamp,
  }) {
    if (encoded.isEmpty) {
      return const [];
    }

    final points = <RoutePoint>[];
    final anchor = (baseTimestamp ?? DateTime.fromMillisecondsSinceEpoch(0))
        .toUtc();
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      final latDelta = _decodeValue(encoded, index);
      index = latDelta.nextIndex;
      final lngDelta = _decodeValue(encoded, index);
      index = lngDelta.nextIndex;

      lat += latDelta.value;
      lng += lngDelta.value;

      points.add(
        RoutePoint(
          latitude: lat / 1e5,
          longitude: lng / 1e5,
          timestamp: anchor.add(Duration(seconds: points.length)),
        ),
      );
    }

    return points;
  }

  static ({int value, int nextIndex}) _decodeValue(
    String encoded,
    int startIndex,
  ) {
    var result = 0;
    var shift = 0;
    var index = startIndex;
    int byte;

    do {
      if (index >= encoded.length) {
        break;
      }
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);

    final delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
    return (value: delta, nextIndex: index);
  }
}
