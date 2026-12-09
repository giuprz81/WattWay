import '../entities/vehicle_profile.dart';
import '../repositories/vehicle_profile_repository.dart';

/// Persists a vehicle profile through the domain repository contract.
class SaveVehicleProfileUseCase {
  const SaveVehicleProfileUseCase(this._repository);

  final VehicleProfileRepository _repository;

  Future<void> call(VehicleProfile profile) => _repository.save(profile);
}
