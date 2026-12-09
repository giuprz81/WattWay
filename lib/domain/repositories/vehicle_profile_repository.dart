import '../entities/vehicle_profile.dart';

abstract interface class VehicleProfileRepository {
  Future<VehicleProfile?> load();

  Future<void> save(VehicleProfile profile);
}
