import '../entities/geo_coordinate.dart';
import '../repositories/device_location_repository.dart';

class GetCurrentLocationUseCase {
  const GetCurrentLocationUseCase(this._repository);

  final DeviceLocationRepository _repository;

  Future<GeoCoordinate> call() => _repository.getCurrentLocation();
}
