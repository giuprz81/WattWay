import '../entities/charging_station.dart';
import '../repositories/charging_station_repository.dart';

class GetChargingStationDetailsUseCase {
  const GetChargingStationDetailsUseCase(this._repository);

  final ChargingStationRepository _repository;

  /// Returns null for an unknown ID; blank identifiers are invalid arguments.
  Future<ChargingStation?> call(String id) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be blank.');
    }
    return _repository.findById(id);
  }
}
