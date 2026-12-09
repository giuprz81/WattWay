import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_establishment_type.dart';
import 'package:wattway/domain/entities/charging_station_search_criteria.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/charging_station_search_result.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';

void main() {
  test('supports administrative search from country down to city', () {
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(
        countryCode: 'ec',
        province: 'Pichincha',
        city: 'Quito',
      ),
      connectorTypes: const {ConnectorType.type2, ConnectorType.ccs2},
      establishmentTypes: const {
        ChargingEstablishmentType.shoppingMall,
        ChargingEstablishmentType.supermarket,
      },
      accessTypes: const {
        ChargingStationAccessType.public,
        ChargingStationAccessType.customersOnly,
      },
    );

    final area = criteria.area as AdministrativeSearchArea;
    expect(area.countryCode, 'EC');
    expect(area.city, 'Quito');
    expect(criteria.connectorTypes, {ConnectorType.type2, ConnectorType.ccs2});
    expect(criteria.establishmentTypes, {
      ChargingEstablishmentType.shoppingMall,
      ChargingEstablishmentType.supermarket,
    });
    expect(criteria.accessTypes, {
      ChargingStationAccessType.public,
      ChargingStationAccessType.customersOnly,
    });
    expect(criteria.pageSize, 50);
  });

  test('classification filters default to no filter and remain immutable', () {
    final area = AdministrativeSearchArea(countryCode: 'EC');
    final defaults = ChargingStationSearchCriteria(area: area);
    expect(defaults.establishmentTypes, isEmpty);
    expect(defaults.accessTypes, isEmpty);

    final establishmentTypes = <ChargingEstablishmentType>{
      ChargingEstablishmentType.hotel,
    };
    final accessTypes = <ChargingStationAccessType>{
      ChargingStationAccessType.unknown,
    };
    final criteria = ChargingStationSearchCriteria(
      area: area,
      establishmentTypes: establishmentTypes,
      accessTypes: accessTypes,
    );
    establishmentTypes.add(ChargingEstablishmentType.parking);
    accessTypes.add(ChargingStationAccessType.public);

    expect(criteria.establishmentTypes, {ChargingEstablishmentType.hotel});
    expect(criteria.accessTypes, {ChargingStationAccessType.unknown});
    expect(
      () => criteria.establishmentTypes.add(ChargingEstablishmentType.other),
      throwsUnsupportedError,
    );
    expect(
      () => criteria.accessTypes.add(ChargingStationAccessType.customersOnly),
      throwsUnsupportedError,
    );
  });

  test('supports bounding box and rejects reversed bounds', () {
    final area = BoundingBoxSearchArea(
      southWest: GeoCoordinate(latitude: -1, longitude: -79),
      northEast: GeoCoordinate(latitude: 1, longitude: -78),
    );
    expect(area.southWest.latitude, -1);
    expect(
      () => BoundingBoxSearchArea(
        southWest: GeoCoordinate(latitude: 1, longitude: -79),
        northEast: GeoCoordinate(latitude: -1, longitude: -78),
      ),
      throwsArgumentError,
    );
  });

  test('supports a finite positive radius', () {
    expect(
      RadiusSearchArea(
        center: GeoCoordinate(latitude: 0, longitude: 0),
        radiusMeters: 5000,
      ).radiusMeters,
      5000,
    );
    expect(
      () => RadiusSearchArea(
        center: GeoCoordinate(latitude: 0, longitude: 0),
        radiusMeters: double.infinity,
      ),
      throwsArgumentError,
    );
    expect(
      () => RadiusSearchArea(
        center: GeoCoordinate(latitude: 0, longitude: 0),
        radiusMeters: 0,
      ),
      throwsArgumentError,
    );
  });

  test('validates page boundaries and optional cursor', () {
    final area = AdministrativeSearchArea(countryCode: 'EC');
    expect(ChargingStationSearchCriteria(area: area, pageSize: 1).pageSize, 1);
    expect(
      ChargingStationSearchCriteria(area: area, pageSize: 100).pageSize,
      100,
    );
    expect(
      () => ChargingStationSearchCriteria(area: area, pageSize: 0),
      throwsArgumentError,
    );
    expect(
      () => ChargingStationSearchCriteria(area: area, pageSize: 101),
      throwsArgumentError,
    );
    expect(
      () => ChargingStationSearchCriteria(area: area, cursor: ' '),
      throwsArgumentError,
    );
  });

  test('result keeps an immutable station list and optional cursor', () {
    final result = ChargingStationSearchResult(
      stations: const [],
      nextCursor: 'next',
    );
    expect(result.stations, isEmpty);
    expect(result.nextCursor, 'next');
  });
}
