import '../entities/charging_station.dart';
import '../entities/charging_station_search_criteria.dart';
import '../entities/charging_station_search_result.dart';

abstract interface class ChargingStationRepository {
  Future<ChargingStationSearchResult> search(
    ChargingStationSearchCriteria criteria,
  );

  /// Returns null when no station has the requested identifier.
  Future<ChargingStation?> findById(String id);
}

enum ChargingStationRepositoryFailure {
  invalidCriteria,
  unavailable,
  timeout,
  invalidResponse,
  unexpected,
}

class ChargingStationRepositoryException implements Exception {
  const ChargingStationRepositoryException(this.failure);

  final ChargingStationRepositoryFailure failure;
}
