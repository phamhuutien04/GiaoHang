import 'dart:math' as math;

const minimumRouteDistanceMeters = 15.0;

double routeDistanceMeters(
  double startLatitude,
  double startLongitude,
  double endLatitude,
  double endLongitude,
) {
  const radians = math.pi / 180;
  final deltaLat = (endLatitude - startLatitude) * radians;
  final deltaLon = (endLongitude - startLongitude) * radians;
  final halfLat = math.sin(deltaLat / 2);
  final halfLon = math.sin(deltaLon / 2);
  final chord = (halfLat * halfLat +
          math.cos(startLatitude * radians) *
              math.cos(endLatitude * radians) *
              halfLon *
              halfLon)
      .clamp(0.0, 1.0);
  return 2 * 6371008.8 * math.asin(math.sqrt(chord));
}
