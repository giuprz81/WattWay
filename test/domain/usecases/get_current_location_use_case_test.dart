import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/repositories/device_location_repository.dart';
import 'package:wattway/domain/usecases/get_current_location_use_case.dart';

void main() {
  test('delegates current location retrieval to the Domain contract', () async {
    final repository = _FakeDeviceLocationRepository(
      GeoCoordinate(latitude: -0.1807, longitude: -78.4678),
    );

    final coordinate = await GetCurrentLocationUseCase(repository)();

    expect(coordinate, repository.coordinate);
    expect(repository.calls, 1);
  });

  test('propagates semantic failures unchanged', () async {
    final repository = _FakeDeviceLocationRepository.failure(
      const DeviceLocationException(DeviceLocationFailure.permissionDenied),
    );

    await expectLater(
      GetCurrentLocationUseCase(repository)(),
      throwsA(
        isA<DeviceLocationException>().having(
          (exception) => exception.failure,
          'failure',
          DeviceLocationFailure.permissionDenied,
        ),
      ),
    );
  });
}

class _FakeDeviceLocationRepository implements DeviceLocationRepository {
  _FakeDeviceLocationRepository(this.coordinate) : error = null;

  _FakeDeviceLocationRepository.failure(this.error) : coordinate = null;

  final GeoCoordinate? coordinate;
  final DeviceLocationException? error;
  int calls = 0;

  @override
  Future<GeoCoordinate> getCurrentLocation() async {
    calls++;
    if (error case final exception?) throw exception;
    return coordinate!;
  }
}
