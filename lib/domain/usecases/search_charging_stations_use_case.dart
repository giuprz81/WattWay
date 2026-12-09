import '../entities/charging_station_search_criteria.dart';
import '../entities/charging_station_search_result.dart';
import '../repositories/charging_station_repository.dart';

class SearchChargingStationsUseCase {
  const SearchChargingStationsUseCase(this._repository);

  final ChargingStationRepository _repository;

  Future<ChargingStationSearchResult> call(
    ChargingStationSearchCriteria criteria,
  ) => _repository.search(criteria);
}
