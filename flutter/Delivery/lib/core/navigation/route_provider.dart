import 'dart:math';

import 'package:latlong2/latlong.dart';

/// Calculated route summary between pickup/driver and destination.
class DeliveryRouteEstimate {
  const DeliveryRouteEstimate({
    required this.polyline,
    required this.distanceKm,
    required this.estimatedMinutes,
    required this.providerName,
  });

  final List<LatLng> polyline;
  final double distanceKm;
  final int estimatedMinutes;
  final String providerName;
}

/// Abstract route provider so production deployments can plug in a backend-proxied
/// OSRM/Mapbox/Google routing engine without embedding secret API keys in Flutter.
abstract class DeliveryRouteProvider {
  Future<DeliveryRouteEstimate> estimateRoute({
    required LatLng origin,
    required LatLng destination,
    double averageSpeedKmh = 30.0,
  });
}

/// Zero-secret Haversine route provider used safely offline and as default fallback.
class HaversineRouteProvider implements DeliveryRouteProvider {
  const HaversineRouteProvider();

  static double haversineKm(LatLng a, LatLng b) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(b.latitude - a.latitude);
    final dLng = _degToRad(b.longitude - a.longitude);
    final sinLat = sin(dLat / 2);
    final sinLng = sin(dLng / 2);
    final h = sinLat * sinLat +
        cos(_degToRad(a.latitude)) *
            cos(_degToRad(b.latitude)) *
            sinLng *
            sinLng;
    final c = 2 * atan2(sqrt(h), sqrt(1 - h));
    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * pi / 180.0;

  @override
  Future<DeliveryRouteEstimate> estimateRoute({
    required LatLng origin,
    required LatLng destination,
    double averageSpeedKmh = 30.0,
  }) async {
    final km = haversineKm(origin, destination);
    final minutes = max(2, ((km / averageSpeedKmh) * 60).round());
    return DeliveryRouteEstimate(
      polyline: <LatLng>[origin, destination],
      distanceKm: double.parse(km.toStringAsFixed(2)),
      estimatedMinutes: minutes,
      providerName: 'Haversine straight line',
    );
  }
}

/// Generates external navigation deep links without requiring secret API keys.
abstract final class ExternalNavigationLinks {
  static String googleMapsDirections(double lat, double lng) =>
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving';

  static String openStreetMapDirections(double lat, double lng) =>
      'https://www.openstreetmap.org/directions?to=$lat,$lng';

  static String geoUri(double lat, double lng, {String? label}) {
    final encodedLabel =
        label != null ? Uri.encodeComponent(label) : 'AurexSafe';
    return 'geo:$lat,$lng?q=$lat,$lng($encodedLabel)';
  }
}
