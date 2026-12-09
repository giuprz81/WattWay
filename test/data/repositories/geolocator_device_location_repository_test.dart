import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wattway/data/datasources/geolocator_location_data_source.dart';
import 'package:wattway/data/repositories/geolocator_device_location_repository.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/repositories/device_location_repository.dart';

void main() {
  test('converts a valid provider position to the Domain coordinate', () async {
    final repository = GeolocatorDeviceLocationRepository(
      GeolocatorLocationDataSource(
        pluginGateway: _FakeGeolocatorGateway(
          position: (latitude: -0.1807, longitude: -78.4678),
        ),
      ),
    );

    expect(
      await repository.getCurrentLocation(),
      GeoCoordinate(latitude: -0.1807, longitude: -78.4678),
    );
  });

  test('rejects invalid provider coordinates as a semantic failure', () async {
    for (final position in <DevicePosition>[
      (latitude: 91, longitude: 0),
      (latitude: double.nan, longitude: 0),
      (latitude: 0, longitude: double.infinity),
    ]) {
      final repository = GeolocatorDeviceLocationRepository(
        GeolocatorLocationDataSource(
          pluginGateway: _FakeGeolocatorGateway(position: position),
        ),
      );

      await expectLater(
        repository.getCurrentLocation(),
        throwsA(
          isA<DeviceLocationException>().having(
            (exception) => exception.failure,
            'failure',
            DeviceLocationFailure.invalidCoordinates,
          ),
        ),
      );
    }
  });
}

class _FakeGeolocatorGateway implements GeolocatorPluginGateway {
  _FakeGeolocatorGateway({required this.position});

  final DevicePosition position;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<DevicePosition> getCurrentPosition({
    required Duration timeLimit,
  }) async => position;
}
