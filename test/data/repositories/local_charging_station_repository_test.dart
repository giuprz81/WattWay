import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/datasources/charging_station_asset_data_source.dart';
import 'package:wattway/data/models/charging_station_model_mapper.dart';
import 'package:wattway/data/repositories/local_charging_station_repository.dart';
import 'package:wattway/data/models/charging_station_data_format_exception.dart';
import 'package:wattway/data/repositories/charging_station_catalog_diagnostic.dart';
import 'package:wattway/domain/entities/charging_establishment_type.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/charging_station_search_criteria.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/repositories/charging_station_repository.dart';
import 'package:wattway/domain/services/geodesic_distance_calculator.dart';

import '../support/charging_station_geojson_fixtures.dart';

void main() {
  test('retries asset loading after the first read fails', () async {
    var loadCalls = 0;
    final source = chargingStationCatalog([
      chargingStationFeature(id: 'retry-after-read-failure'),
    ]);
    final repository = LocalChargingStationRepository(
      ChargingStationAssetDataSource(
        assetLoader: (_) async {
          loadCalls++;
          if (loadCalls == 1) throw StateError('temporary read failure');
          return source;
        },
      ),
    );

    await expectLater(
      repository.findById('retry-after-read-failure'),
      throwsA(_failure(ChargingStationRepositoryFailure.unavailable)),
    );
    expect(loadCalls, 1);

    final station = await repository.findById('retry-after-read-failure');

    expect(station?.id, 'retry-after-read-failure');
    expect(loadCalls, 2);
  });

  test('reuses a successfully loaded catalog', () async {
    var loadCalls = 0;
    final repository = LocalChargingStationRepository(
      ChargingStationAssetDataSource(
        assetLoader: (_) async {
          loadCalls++;
          return chargingStationCatalog([
            chargingStationFeature(id: 'cached-fixture'),
          ]);
        },
      ),
    );
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
    );

    final page = await repository.search(criteria);
    final station = await repository.findById('cached-fixture');

    expect(page.stations.map((entry) => entry.id), ['cached-fixture']);
    expect(station?.id, 'cached-fixture');
    expect(loadCalls, 1);
  });

  test('concurrent queries share one pending catalog load', () async {
    final loadCompleter = Completer<String>();
    var loadCalls = 0;
    final repository = LocalChargingStationRepository(
      ChargingStationAssetDataSource(
        assetLoader: (_) {
          loadCalls++;
          return loadCompleter.future;
        },
      ),
    );
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
    );

    final pageFuture = repository.search(criteria);
    final stationFuture = repository.findById('concurrent-fixture');
    expect(loadCalls, 1);

    loadCompleter.complete(
      chargingStationCatalog([
        chargingStationFeature(id: 'concurrent-fixture'),
      ]),
    );
    final page = await pageFuture;
    final station = await stationFuture;

    expect(page.stations.map((entry) => entry.id), ['concurrent-fixture']);
    expect(station?.id, 'concurrent-fixture');
    expect(loadCalls, 1);
  });

  test(
    'a catalog processing failure can be retried and is then cached',
    () async {
      var loadCalls = 0;
      final repository = LocalChargingStationRepository(
        ChargingStationAssetDataSource(
          assetLoader: (_) async {
            loadCalls++;
            if (loadCalls == 1) return '{"type":"FeatureCollection"}';
            return chargingStationCatalog([
              chargingStationFeature(id: 'retry-after-parse-failure'),
            ]);
          },
        ),
      );
      final criteria = ChargingStationSearchCriteria(
        area: AdministrativeSearchArea(countryCode: 'EC'),
      );

      await expectLater(
        repository.search(criteria),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidResponse)),
      );
      final page = await repository.search(criteria);
      final station = await repository.findById('retry-after-parse-failure');

      expect(page.stations.map((entry) => entry.id), [
        'retry-after-parse-failure',
      ]);
      expect(station?.id, 'retry-after-parse-failure');
      expect(loadCalls, 2);
    },
  );

  test(
    'search on the versioned empty catalog returns a valid empty page',
    () async {
      final repository = _repository(chargingStationCatalog(const []));
      final result = await repository.search(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(countryCode: 'EC'),
        ),
      );

      expect(result.stations, isEmpty);
      expect(result.nextCursor, isNull);
    },
  );

  test('retains public, customersOnly and unknown access records', () async {
    final repository = _repository(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'public-fixture',
          publicAccessConfirmed: true,
        ),
        chargingStationFeature(
          id: 'customers-fixture',
          publicAccessConfirmed: false,
          accessType: 'customersOnly',
          includeAccessType: true,
        ),
        chargingStationFeature(
          id: 'unknown-explicit-fixture',
          publicAccessConfirmed: null,
          accessType: 'unknown',
          includeAccessType: true,
        ),
        chargingStationFeature(
          id: 'unknown-legacy-fixture',
          publicAccessConfirmed: false,
        ),
        chargingStationFeature(
          id: 'missing-legacy-fixture',
          includeAccessConfirmation: false,
        ),
      ]),
    );
    final result = await repository.search(
      ChargingStationSearchCriteria(
        area: AdministrativeSearchArea(countryCode: 'EC'),
      ),
    );

    expect(result.stations.map((station) => station.id), [
      'customers-fixture',
      'missing-legacy-fixture',
      'public-fixture',
      'unknown-explicit-fixture',
      'unknown-legacy-fixture',
    ]);
    expect(
      result.stations
          .singleWhere((station) => station.id == 'customers-fixture')
          .accessType,
      ChargingStationAccessType.customersOnly,
    );
    expect(
      result.stations
          .singleWhere((station) => station.id == 'unknown-legacy-fixture')
          .accessType,
      ChargingStationAccessType.unknown,
    );
  });

  test(
    'filters public, customersOnly, both and explicitly unknown access',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(id: 'public-fixture'),
          chargingStationFeature(
            id: 'customers-fixture',
            publicAccessConfirmed: false,
            accessType: 'customersOnly',
            includeAccessType: true,
          ),
          chargingStationFeature(
            id: 'unknown-fixture',
            publicAccessConfirmed: false,
            accessType: 'unknown',
            includeAccessType: true,
          ),
        ]),
      );
      final area = AdministrativeSearchArea(countryCode: 'EC');

      Future<List<String>> find(
        Set<ChargingStationAccessType> accessTypes,
      ) async => (await repository.search(
        ChargingStationSearchCriteria(area: area, accessTypes: accessTypes),
      )).stations.map((station) => station.id).toList();

      expect(await find(const {ChargingStationAccessType.public}), [
        'public-fixture',
      ]);
      expect(await find(const {ChargingStationAccessType.customersOnly}), [
        'customers-fixture',
      ]);
      expect(
        await find(const {
          ChargingStationAccessType.public,
          ChargingStationAccessType.customersOnly,
        }),
        ['customers-fixture', 'public-fixture'],
      );
      expect(await find(const {ChargingStationAccessType.unknown}), [
        'unknown-fixture',
      ]);
    },
  );

  test(
    'filters by establishment type and keeps unclassified values nullable',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'mall-fixture',
            establishmentType: 'shoppingMall',
            includeEstablishmentType: true,
          ),
          chargingStationFeature(
            id: 'hotel-fixture',
            establishmentType: 'hotel',
            includeEstablishmentType: true,
          ),
          chargingStationFeature(id: 'unclassified-fixture'),
        ]),
      );
      final area = AdministrativeSearchArea(countryCode: 'EC');
      final all = await repository.search(
        ChargingStationSearchCriteria(area: area),
      );
      final malls = await repository.search(
        ChargingStationSearchCriteria(
          area: area,
          establishmentTypes: const {ChargingEstablishmentType.shoppingMall},
        ),
      );
      final unclassified = all.stations.singleWhere(
        (station) => station.id == 'unclassified-fixture',
      );

      expect(all.stations, hasLength(3));
      expect(malls.stations.map((station) => station.id), ['mall-fixture']);
      expect(unclassified.establishmentType, isNull);
    },
  );

  test(
    'keeps explicit access canonical and reports legacy contradictions',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'canonical-customers-fixture',
            publicAccessConfirmed: true,
            accessType: 'customersOnly',
            includeAccessType: true,
          ),
          chargingStationFeature(
            id: 'canonical-public-fixture',
            publicAccessConfirmed: false,
            accessType: 'public',
            includeAccessType: true,
          ),
        ]),
      );
      final result = await repository.search(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(countryCode: 'EC'),
        ),
      );
      final warnings = repository.diagnostics
          .where(
            (diagnostic) =>
                diagnostic.severity ==
                ChargingStationCatalogDiagnosticSeverity.warning,
          )
          .toList();

      expect(
        result.stations
            .singleWhere(
              (station) => station.id == 'canonical-customers-fixture',
            )
            .accessType,
        ChargingStationAccessType.customersOnly,
      );
      expect(
        result.stations
            .singleWhere((station) => station.id == 'canonical-public-fixture')
            .accessType,
        ChargingStationAccessType.public,
      );
      expect(warnings, hasLength(2));
      expect(
        warnings.map((diagnostic) => diagnostic.featureId),
        containsAll([
          'canonical-customers-fixture',
          'canonical-public-fixture',
        ]),
      );
      expect(
        warnings.every(
          (diagnostic) => diagnostic.fieldPath.endsWith('accessType'),
        ),
        isTrue,
      );
    },
  );

  test(
    'matches administrative country, province and city case-insensitively',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(id: 'quito-fixture'),
          chargingStationFeature(
            id: 'other-city-fixture',
            extraProperties: {'city': 'Other Fixture City'},
          ),
        ]),
      );
      final result = await repository.search(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(
            countryCode: 'ec',
            province: 'fixture province',
            city: 'FIXTURE CITY',
          ),
        ),
      );

      expect(result.stations.map((station) => station.id), ['quito-fixture']);
    },
  );

  test(
    'includes bounding-box boundaries and excludes coordinates outside',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'inside-fixture',
            longitude: -78,
            latitude: 0,
          ),
          chargingStationFeature(
            id: 'outside-fixture',
            longitude: -80,
            latitude: 0,
          ),
        ]),
      );
      final result = await repository.search(
        ChargingStationSearchCriteria(
          area: BoundingBoxSearchArea(
            southWest: GeoCoordinate(latitude: 0, longitude: -78),
            northEast: GeoCoordinate(latitude: 1, longitude: -77),
          ),
        ),
      );

      expect(result.stations.map((station) => station.id), ['inside-fixture']);
    },
  );

  test('radius filter uses geodesic distance in meters', () async {
    final repository = _repository(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'one-degree-fixture',
          longitude: 1,
          latitude: 0,
        ),
      ]),
    );
    final included = await repository.search(
      ChargingStationSearchCriteria(
        area: RadiusSearchArea(
          center: GeoCoordinate(latitude: 0, longitude: 0),
          radiusMeters: 112000,
        ),
      ),
    );
    final excluded = await repository.search(
      ChargingStationSearchCriteria(
        area: RadiusSearchArea(
          center: GeoCoordinate(latitude: 0, longitude: 0),
          radiusMeters: 111000,
        ),
      ),
    );

    expect(included.stations, hasLength(1));
    expect(excluded.stations, isEmpty);
  });

  test('radius search delegates distance calculation to Domain', () async {
    final calculator = _RecordingGeodesicDistanceCalculator();
    final repository = _repository(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'one-degree-fixture',
          longitude: 1,
          latitude: 0,
        ),
      ]),
      calculator,
    );

    final result = await repository.search(
      ChargingStationSearchCriteria(
        area: RadiusSearchArea(
          center: GeoCoordinate(latitude: 0, longitude: 0),
          radiusMeters: 112000,
        ),
      ),
    );

    expect(calculator.calls, 1);
    expect(result.stations.map((station) => station.id), [
      'one-degree-fixture',
    ]);
  });

  test(
    'includes a station exactly on the radius and excludes just outside',
    () async {
      const latitude = 0.0;
      const longitude = 1.0;
      final distance = const GeodesicDistanceCalculator().distanceMeters(
        GeoCoordinate(latitude: 0, longitude: 0),
        GeoCoordinate(latitude: latitude, longitude: longitude),
      );
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'radius-edge-fixture',
            longitude: longitude,
            latitude: latitude,
          ),
        ]),
      );

      final atBoundary = await repository.search(
        ChargingStationSearchCriteria(
          area: RadiusSearchArea(
            center: GeoCoordinate(latitude: 0, longitude: 0),
            radiusMeters: distance,
          ),
        ),
      );
      final justOutside = await repository.search(
        ChargingStationSearchCriteria(
          area: RadiusSearchArea(
            center: GeoCoordinate(latitude: 0, longitude: 0),
            radiusMeters: distance - 0.01,
          ),
        ),
      );

      expect(atBoundary.stations.map((station) => station.id), [
        'radius-edge-fixture',
      ]);
      expect(justOutside.stations, isEmpty);
    },
  );

  test(
    'connector filters match summaries or physical points, not unknown labels',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'summary-match-fixture',
            connectorSummaries: [
              {'type': 'ccs2', 'quantity': 2},
            ],
          ),
          chargingStationFeature(
            id: 'point-match-fixture',
            chargingPoints: [
              {
                'id': 'point-a',
                'connectors': [
                  {'type': 'type2'},
                ],
              },
            ],
          ),
          chargingStationFeature(
            id: 'unknown-connector-fixture',
            connectorSummaries: [
              {
                'type': 'future-format',
                'sourceTypeLabel': 'Fixture future type',
              },
            ],
          ),
        ]),
      );
      final result = await repository.search(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(countryCode: 'EC'),
          connectorTypes: const {ConnectorType.type2, ConnectorType.ccs2},
        ),
      );

      expect(result.stations.map((station) => station.id), [
        'point-match-fixture',
        'summary-match-fixture',
      ]);
    },
  );

  test(
    'paginates in deterministic ID order and rejects stale cursors',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(id: 'station-c'),
          chargingStationFeature(id: 'station-a'),
          chargingStationFeature(id: 'station-b'),
        ]),
      );
      final first = await repository.search(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(countryCode: 'EC'),
          pageSize: 2,
        ),
      );
      final second = await repository.search(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(countryCode: 'EC'),
          pageSize: 2,
          cursor: first.nextCursor,
        ),
      );

      expect(first.stations.map((station) => station.id), [
        'station-a',
        'station-b',
      ]);
      expect(first.nextCursor, isNotNull);
      expect(second.stations.map((station) => station.id), ['station-c']);
      expect(second.nextCursor, isNull);

      await expectLater(
        repository.search(
          ChargingStationSearchCriteria(
            area: AdministrativeSearchArea(countryCode: 'EC'),
            cursor: '{"catalogVersion":"old-catalog","offset":1}',
          ),
        ),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
      );
    },
  );

  test('same criteria cursor continues without gaps or repeated IDs', () async {
    final repository = _repository(
      chargingStationCatalog([
        chargingStationFeature(id: 'station-e'),
        chargingStationFeature(id: 'station-a'),
        chargingStationFeature(id: 'station-d'),
        chargingStationFeature(id: 'station-b'),
        chargingStationFeature(id: 'station-c'),
      ]),
    );
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC', city: 'Fixture City'),
      pageSize: 2,
    );
    final ids = <String>[];
    final firstPage = await repository.search(criteria);
    ids.addAll(firstPage.stations.map((station) => station.id));
    var nextCursor = firstPage.nextCursor;
    while (nextCursor != null) {
      final page = await repository.search(
        ChargingStationSearchCriteria(
          area: criteria.area,
          connectorTypes: criteria.connectorTypes,
          pageSize: criteria.pageSize,
          cursor: nextCursor,
        ),
      );
      ids.addAll(page.stations.map((station) => station.id));
      nextCursor = page.nextCursor;
    }

    expect(ids, [
      'station-a',
      'station-b',
      'station-c',
      'station-d',
      'station-e',
    ]);
    expect(ids.toSet(), hasLength(5));
  });

  test('rejects a cursor reused with different criteria', () async {
    final source = chargingStationCatalog([
      chargingStationFeature(id: 'station-a'),
      chargingStationFeature(id: 'station-b'),
      chargingStationFeature(id: 'station-c'),
    ]);
    final repository = _repository(source);
    final original = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
      pageSize: 1,
    );
    final cursor = (await repository.search(original)).nextCursor!;

    final changedAdminCriteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC', city: 'Other City'),
      pageSize: 1,
      cursor: cursor,
    );
    final changedConnectorCriteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
      connectorTypes: const {ConnectorType.ccs2},
      pageSize: 1,
      cursor: cursor,
    );
    final changedPageSize = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
      pageSize: 2,
      cursor: cursor,
    );
    final changedAreaMode = ChargingStationSearchCriteria(
      area: BoundingBoxSearchArea(
        southWest: GeoCoordinate(latitude: -1, longitude: -80),
        northEast: GeoCoordinate(latitude: 1, longitude: -77),
      ),
      pageSize: 1,
      cursor: cursor,
    );

    await expectLater(
      repository.search(changedAdminCriteria),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
    await expectLater(
      repository.search(changedConnectorCriteria),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
    await expectLater(
      repository.search(changedPageSize),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
    await expectLater(
      repository.search(changedAreaMode),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
  });

  test('rejects a cursor when the catalog version changes', () async {
    final features = [
      chargingStationFeature(id: 'station-a'),
      chargingStationFeature(id: 'station-b'),
    ];
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
      pageSize: 1,
    );
    final firstRepository = _repository(
      chargingStationCatalog(features, catalogVersion: 'fixture-v1'),
    );
    final cursor = (await firstRepository.search(criteria)).nextCursor!;
    final secondRepository = _repository(
      chargingStationCatalog(features, catalogVersion: 'fixture-v2'),
    );

    await expectLater(
      secondRepository.search(
        ChargingStationSearchCriteria(
          area: criteria.area,
          pageSize: criteria.pageSize,
          cursor: cursor,
        ),
      ),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
  });

  test('cursor binds the new access and establishment filters', () async {
    final repository = _repository(
      chargingStationCatalog([
        for (final id in ['hotel-a', 'hotel-b', 'hotel-c'])
          chargingStationFeature(
            id: id,
            establishmentType: 'hotel',
            includeEstablishmentType: true,
            accessType: 'public',
            includeAccessType: true,
          ),
        chargingStationFeature(
          id: 'mall-a',
          establishmentType: 'shoppingMall',
          includeEstablishmentType: true,
          accessType: 'public',
          includeAccessType: true,
        ),
      ]),
    );
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
      establishmentTypes: const {ChargingEstablishmentType.hotel},
      accessTypes: const {ChargingStationAccessType.public},
      pageSize: 1,
    );
    final first = await repository.search(criteria);
    final second = await repository.search(
      ChargingStationSearchCriteria(
        area: criteria.area,
        establishmentTypes: criteria.establishmentTypes,
        accessTypes: criteria.accessTypes,
        pageSize: criteria.pageSize,
        cursor: first.nextCursor,
      ),
    );
    final third = await repository.search(
      ChargingStationSearchCriteria(
        area: criteria.area,
        establishmentTypes: criteria.establishmentTypes,
        accessTypes: criteria.accessTypes,
        pageSize: criteria.pageSize,
        cursor: second.nextCursor,
      ),
    );
    final changedEstablishment = ChargingStationSearchCriteria(
      area: criteria.area,
      establishmentTypes: const {ChargingEstablishmentType.shoppingMall},
      accessTypes: criteria.accessTypes,
      pageSize: criteria.pageSize,
      cursor: first.nextCursor,
    );
    final changedAccess = ChargingStationSearchCriteria(
      area: criteria.area,
      establishmentTypes: criteria.establishmentTypes,
      accessTypes: const {ChargingStationAccessType.customersOnly},
      pageSize: criteria.pageSize,
      cursor: first.nextCursor,
    );

    expect(first.stations.map((station) => station.id), ['hotel-a']);
    expect(second.stations.map((station) => station.id), ['hotel-b']);
    expect(third.stations.map((station) => station.id), ['hotel-c']);
    expect(third.nextCursor, isNull);
    await expectLater(
      repository.search(changedEstablishment),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
    await expectLater(
      repository.search(changedAccess),
      throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
    );
  });

  test('rejects malformed or modified cursors as invalid criteria', () async {
    final repository = _repository(
      chargingStationCatalog([
        chargingStationFeature(id: 'station-a'),
        chargingStationFeature(id: 'station-b'),
        chargingStationFeature(id: 'station-c'),
      ]),
    );
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
      pageSize: 1,
    );
    final cursor = (await repository.search(criteria)).nextCursor!;
    final modified = Map<String, Object?>.from(jsonDecode(cursor) as Map)
      ..['offset'] = 2;

    for (final invalidCursor in ['not-json', jsonEncode(modified)]) {
      await expectLater(
        repository.search(
          ChargingStationSearchCriteria(
            area: criteria.area,
            pageSize: criteria.pageSize,
            cursor: invalidCursor,
          ),
        ),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidCriteria)),
      );
    }
  });

  test(
    'findById returns records regardless of access and null for absent IDs',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(id: 'public-fixture'),
          chargingStationFeature(
            id: 'private-fixture',
            publicAccessConfirmed: false,
          ),
        ]),
      );

      expect(
        (await repository.findById('public-fixture'))?.id,
        'public-fixture',
      );
      expect(
        (await repository.findById('private-fixture'))?.accessType,
        ChargingStationAccessType.unknown,
      );
      expect(await repository.findById('missing-fixture'), isNull);
    },
  );

  test(
    'reports malformed JSON or invalid coordinates instead of dropping records',
    () async {
      final malformed = _repository('{ not GeoJSON');
      final invalidCoordinates = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'invalid-coordinate-fixture',
            latitude: 91,
          ),
        ]),
      );
      final criteria = ChargingStationSearchCriteria(
        area: AdministrativeSearchArea(countryCode: 'EC'),
      );

      await expectLater(
        malformed.search(criteria),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidResponse)),
      );
      await expectLater(
        invalidCoordinates.search(criteria),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidResponse)),
      );
    },
  );

  test(
    'diagnoses a malformed private feature before access filtering',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(id: 'valid-public-fixture'),
          chargingStationFeature(
            id: 'private-malformed-fixture',
            publicAccessConfirmed: false,
            latitude: 91,
          ),
        ]),
      );

      await expectLater(
        repository.search(
          ChargingStationSearchCriteria(
            area: AdministrativeSearchArea(countryCode: 'EC'),
          ),
        ),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidResponse)),
      );

      final diagnostic = repository.lastDiagnostic!;
      expect(
        diagnostic.errorType,
        ChargingStationDataErrorType.invalidDomainValue,
      );
      expect(diagnostic.featureId, 'private-malformed-fixture');
      expect(diagnostic.fieldPath, contains('coordinates'));
      expect(diagnostic.cause, isA<ArgumentError>());
    },
  );

  test(
    'diagnoses invalid infrastructure status with feature and field path',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'confirmed-without-date-fixture',
            infrastructureVerificationStatus: 'confirmed',
            includeInfrastructureVerificationStatus: true,
          ),
        ]),
      );

      await expectLater(
        repository.search(
          ChargingStationSearchCriteria(
            area: AdministrativeSearchArea(countryCode: 'EC'),
          ),
        ),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidResponse)),
      );

      final diagnostic = repository.lastDiagnostic!;
      expect(diagnostic.featureId, 'confirmed-without-date-fixture');
      expect(diagnostic.fieldPath, contains('infrastructureVerificationAt'));
      expect(diagnostic.errorType, ChargingStationDataErrorType.invalidField);
      expect(diagnostic.cause, isA<ChargingStationDataFormatException>());
    },
  );

  test('maps asset read failures to unavailable', () async {
    final repository = LocalChargingStationRepository(
      ChargingStationAssetDataSource(
        assetLoader: (_) async => throw StateError('fixture read failure'),
      ),
    );

    await expectLater(
      repository.findById('station-a'),
      throwsA(_failure(ChargingStationRepositoryFailure.unavailable)),
    );
  });

  test(
    'rejects duplicate station IDs instead of returning duplicates',
    () async {
      final repository = _repository(
        chargingStationCatalog([
          chargingStationFeature(id: 'duplicate-fixture'),
          chargingStationFeature(id: 'duplicate-fixture'),
        ]),
      );

      await expectLater(
        repository.search(
          ChargingStationSearchCriteria(
            area: AdministrativeSearchArea(countryCode: 'EC'),
          ),
        ),
        throwsA(_failure(ChargingStationRepositoryFailure.invalidResponse)),
      );
    },
  );
}

LocalChargingStationRepository _repository(
  String source, [
  GeodesicDistanceCalculator distanceCalculator =
      const GeodesicDistanceCalculator(),
]) => LocalChargingStationRepository(
  ChargingStationAssetDataSource(assetLoader: (_) async => source),
  const ChargingStationModelMapper(),
  null,
  distanceCalculator,
);

class _RecordingGeodesicDistanceCalculator extends GeodesicDistanceCalculator {
  int calls = 0;

  @override
  double distanceMeters(GeoCoordinate first, GeoCoordinate second) {
    calls++;
    return super.distanceMeters(first, second);
  }
}

Matcher _failure(ChargingStationRepositoryFailure failure) =>
    isA<ChargingStationRepositoryException>().having(
      (error) => error.failure,
      'failure',
      failure,
    );
