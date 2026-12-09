import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/services/geodesic_distance_calculator.dart';

void main() {
  const calculator = GeodesicDistanceCalculator();

  test('calculates a known one-degree equatorial distance in metres', () {
    final distance = calculator.distanceMeters(
      GeoCoordinate(latitude: 0, longitude: 0),
      GeoCoordinate(latitude: 0, longitude: 1),
    );

    expect(distance, closeTo(111195.08, 0.02));
  });

  test('returns zero for coincident coordinates', () {
    final coordinate = GeoCoordinate(latitude: -0.2, longitude: 78.5);

    expect(calculator.distanceMeters(coordinate, coordinate), 0);
  });

  test('handles antimeridian and valid coordinate limits', () {
    final acrossAntimeridian = calculator.distanceMeters(
      GeoCoordinate(latitude: 0, longitude: 179.9),
      GeoCoordinate(latitude: 0, longitude: -179.9),
    );
    final antipodalLimits = calculator.distanceMeters(
      GeoCoordinate(latitude: 0, longitude: 0),
      GeoCoordinate(latitude: 0, longitude: 180),
    );
    final polarLimits = calculator.distanceMeters(
      GeoCoordinate(latitude: 90, longitude: -180),
      GeoCoordinate(latitude: -90, longitude: 180),
    );

    expect(acrossAntimeridian, closeTo(22239.02, 0.1));
    expect(antipodalLimits, closeTo(20015114.44, 0.1));
    expect(polarLimits, closeTo(20015114.44, 0.1));
    expect(acrossAntimeridian.isFinite, isTrue);
  });
}
