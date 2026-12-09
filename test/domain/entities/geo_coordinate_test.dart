import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';

void main() {
  test('accepts all four WGS84 boundaries and supports value equality', () {
    expect(() => GeoCoordinate(latitude: -90, longitude: 0), returnsNormally);
    expect(() => GeoCoordinate(latitude: 90, longitude: 0), returnsNormally);
    expect(() => GeoCoordinate(latitude: 0, longitude: -180), returnsNormally);
    expect(() => GeoCoordinate(latitude: 0, longitude: 180), returnsNormally);
    expect(
      GeoCoordinate(latitude: -90, longitude: -180),
      GeoCoordinate(latitude: -90, longitude: -180),
    );
  });

  test('rejects coordinates outside the valid range', () {
    expect(
      () => GeoCoordinate(latitude: -90.001, longitude: 0),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: 90.001, longitude: 0),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: 0, longitude: -180.001),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: 0, longitude: 180.001),
      throwsArgumentError,
    );
  });

  test('rejects NaN and infinite coordinates', () {
    expect(
      () => GeoCoordinate(latitude: double.nan, longitude: 0),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: double.negativeInfinity, longitude: 0),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: 0, longitude: double.nan),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: 0, longitude: double.negativeInfinity),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: 0, longitude: double.infinity),
      throwsArgumentError,
    );
  });
}
