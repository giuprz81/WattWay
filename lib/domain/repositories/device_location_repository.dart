import '../entities/geo_coordinate.dart';

/// Semantic failures that can occur while requesting the device location.
enum DeviceLocationFailure {
  permissionDenied,
  serviceUnavailable,
  timeout,
  invalidCoordinates,
  unexpected,
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.failure);

  final DeviceLocationFailure failure;
}

/// Provides a one-shot location without exposing platform or plugin details.
abstract interface class DeviceLocationRepository {
  Future<GeoCoordinate> getCurrentLocation();
}
