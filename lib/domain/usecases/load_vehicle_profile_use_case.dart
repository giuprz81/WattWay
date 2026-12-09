import '../entities/vehicle_profile.dart';
import '../repositories/vehicle_profile_repository.dart';

/// Loads the locally persisted vehicle profile, if one exists.
class LoadVehicleProfileUseCase {
  const LoadVehicleProfileUseCase(this._repository);

  final VehicleProfileRepository _repository;

  Future<VehicleProfile?> call() => _repository.load();
}
