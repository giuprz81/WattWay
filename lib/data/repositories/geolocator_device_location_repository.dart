import '../../domain/entities/geo_coordinate.dart';
import '../../domain/repositories/device_location_repository.dart';
import '../datasources/geolocator_location_data_source.dart';

class GeolocatorDeviceLocationRepository implements DeviceLocationRepository {
  const GeolocatorDeviceLocationRepository(this._dataSource);

  final GeolocatorLocationDataSource _dataSource;

  @override
  Future<GeoCoordinate> getCurrentLocation() async {
    try {
      final position = await _dataSource.getCurrentPosition();
      try {
        return GeoCoordinate(
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } on ArgumentError {
        throw const DeviceLocationException(
          DeviceLocationFailure.invalidCoordinates,
        );
      }
    } on DeviceLocationException {
      rethrow;
    } catch (_) {
      throw const DeviceLocationException(DeviceLocationFailure.unexpected);
    }
  }
}
