import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_search_criteria.dart';
import 'package:wattway/domain/entities/charging_station_search_result.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/repositories/charging_station_repository.dart';
import 'package:wattway/domain/usecases/get_charging_station_details_use_case.dart';
import 'package:wattway/domain/usecases/search_charging_stations_use_case.dart';

void main() {
  final station = ChargingStation(
    id: 'station-fixture',
    countryCode: 'EC',
    sources: [
      StationSourceRecord(
        sourceName: 'Fixture source',
        importedAt: DateTime.utc(2026),
      ),
    ],
  );
  final repository = _FakeChargingStationRepository(station);

  test(
    'search use case delegates the criteria and returns the result',
    () async {
      final criteria = ChargingStationSearchCriteria(
        area: AdministrativeSearchArea(countryCode: 'EC', city: 'Fixture city'),
      );
      final result = await SearchChargingStationsUseCase(repository)(criteria);

      expect(repository.searchedCriteria, same(criteria));
      expect(result.stations, [station]);
    },
  );

  test(
    'details use case returns a station or null from the repository',
    () async {
      final useCase = GetChargingStationDetailsUseCase(repository);

      expect(await useCase('station-fixture'), station);
      expect(await useCase('missing-fixture'), isNull);
      expect(repository.requestedId, 'missing-fixture');
    },
  );

  test('details use case rejects a blank identifier', () {
    expect(
      () => GetChargingStationDetailsUseCase(repository)('  '),
      throwsArgumentError,
    );
  });
}

class _FakeChargingStationRepository implements ChargingStationRepository {
  _FakeChargingStationRepository(this.station);

  final ChargingStation station;
  ChargingStationSearchCriteria? searchedCriteria;
  String? requestedId;

  @override
  Future<ChargingStationSearchResult> search(
    ChargingStationSearchCriteria criteria,
  ) async {
    searchedCriteria = criteria;
    return ChargingStationSearchResult(stations: [station]);
  }

  @override
  Future<ChargingStation?> findById(String id) async {
    requestedId = id;
    return id == station.id ? station : null;
  }
}
