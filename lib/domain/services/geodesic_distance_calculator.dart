import 'dart:math' as math;

import '../entities/geo_coordinate.dart';

/// Calculates great-circle distance in metres using the Haversine formula.
///
/// The result is a straight-line surface distance, not a road distance.
class GeodesicDistanceCalculator {
  const GeodesicDistanceCalculator();

  static const double earthMeanRadiusMeters = 6371008.8;

  double distanceMeters(GeoCoordinate first, GeoCoordinate second) {
    final latitudeDelta = _radians(second.latitude - first.latitude);
    final longitudeDelta = _radians(second.longitude - first.longitude);
    final firstLatitude = _radians(first.latitude);
    final secondLatitude = _radians(second.latitude);
    final rawHaversine =
        math.pow(math.sin(latitudeDelta / 2), 2) +
        math.cos(firstLatitude) *
            math.cos(secondLatitude) *
            math.pow(math.sin(longitudeDelta / 2), 2);
    final haversine = rawHaversine.clamp(0.0, 1.0).toDouble();
    final centralAngle =
        2 * math.atan2(math.sqrt(haversine), math.sqrt(1 - haversine));
    return earthMeanRadiusMeters * centralAngle;
  }

  static double _radians(double degrees) => degrees * math.pi / 180;
}
