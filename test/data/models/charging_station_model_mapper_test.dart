import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/models/charging_station_data_format_exception.dart';
import 'package:wattway/data/models/charging_station_catalog_model.dart';
import 'package:wattway/data/models/charging_station_model_mapper.dart';
import 'package:wattway/domain/entities/charging_point.dart';
import 'package:wattway/domain/entities/charging_establishment_type.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_source_record.dart';

import '../support/charging_station_geojson_fixtures.dart';

void main() {
  const mapper = ChargingStationModelMapper();

  test('maps physical points and keeps unknown source connector labels', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          chargingPoints: [
            {
              'id': 'physical-point-fixture',
              'sourceId': 'source-point-fixture',
              'connectors': [
                {'type': 'type2', 'maxPowerKw': 22.0},
                {
                  'type': 'future-format',
                  'sourceTypeLabel': 'Original uncommon fixture label',
                },
              ],
            },
          ],
        ),
      ]),
    );

    final station = mapper.toDomain(catalog.features.single);
    final point = station.chargingPoints!.single;

    expect(point, isA<ChargingPoint>());
    expect(point.id, 'physical-point-fixture');
    expect(point.sourceId, 'source-point-fixture');
    expect(point.connectors![0].type, ConnectorType.type2);
    expect(point.connectors![0].id, isNull);
    expect(point.connectors![0].maxPowerKw, 22);
    expect(point.connectors![1].type, isNull);
    expect(
      point.connectors![1].sourceTypeLabel,
      'Original uncommon fixture label',
    );
    expect(point.availability, ConnectorAvailability.unknown);
    expect(station.connectorSummaries, isNull);
    expect(station.attributeEvidence, isEmpty);
    expect(station.availabilityObservations, isEmpty);
  });

  test('keeps aggregate quantities separate from physical points', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          connectorSummaries: [
            {'type': 'ccs2', 'quantity': 3, 'maxPowerKw': 100.0},
          ],
        ),
      ]),
    );

    final station = mapper.toDomain(catalog.features.single);
    expect(station.chargingPoints, isNull);
    expect(station.connectorSummaries!.single.type, ConnectorType.ccs2);
    expect(station.connectorSummaries!.single.quantity, 3);
    expect(station.connectorSummaries!.single.maxPowerKw, 100);
  });

  test('preserves source identifiers, license, dates and verification', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([chargingStationFeature()]),
    );
    final station = mapper.toDomain(catalog.features.single);
    final source = station.sources.single;

    expect(source.sourceName, 'Fixture source');
    expect(source.externalId, 'source-station-station-a');
    expect(source.url, 'https://fixture.invalid/station-a');
    expect(source.licenseReference, 'Fixture license reference');
    expect(source.sourceUpdatedAt, DateTime.utc(2026, 1, 1, 10));
    expect(source.importedAt, DateTime.utc(2026, 1, 2, 10));
    expect(source.lastVerifiedAt, DateTime.utc(2026, 1, 3, 10));
    expect(source.verificationStatus, StationVerificationStatus.verified);
    expect(station.lastVerifiedAt, source.lastVerifiedAt);
  });

  test('maps stable connector and source IDs to shared Domain references', () {
    final verifiedAt = '2026-08-10T12:00:00Z';
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'identified-fixture',
          sources: [
            {
              'id': 'operator-source',
              'sourceName': 'Fixture operator',
              'importedAt': '2026-08-10T11:00:00Z',
              'lastVerifiedAt': verifiedAt,
              'verificationStatus': 'verified',
            },
            {
              'id': 'directory-source',
              'sourceName': 'Fixture directory',
              'importedAt': '2026-08-10T11:00:00Z',
              'verificationStatus': 'unverified',
            },
          ],
          chargingPoints: [
            {
              'id': 'point-one',
              'connectors': [
                {'id': 'port-one', 'type': 'type2', 'maxPowerKw': 7.4},
                {'id': 'port-two', 'type': 'type2', 'maxPowerKw': 11.0},
              ],
            },
          ],
          attributeEvidence: [
            {
              'attribute': 'connectorType',
              'sourceId': 'operator-source',
              'connectorId': 'port-one',
              'verificationStatus': 'verified',
              'verifiedAt': verifiedAt,
            },
            {
              'attribute': 'connectorPower',
              'sourceId': 'operator-source',
              'connectorId': 'port-one',
              'verificationStatus': 'verified',
              'verifiedAt': verifiedAt,
            },
            {
              'attribute': 'connectorType',
              'sourceId': 'operator-source',
              'connectorId': 'port-two',
              'verificationStatus': 'verified',
              'verifiedAt': verifiedAt,
            },
            {
              'attribute': 'connectorPower',
              'sourceId': 'operator-source',
              'connectorId': 'port-two',
              'verificationStatus': 'verified',
              'verifiedAt': verifiedAt,
            },
          ],
          availabilityObservations: [
            {
              'availability': 'available',
              'sourceId': 'operator-source',
              'observedAt': verifiedAt,
              'verificationStatus': 'verified',
            },
            {
              'availability': 'outOfService',
              'sourceId': 'operator-source',
              'connectorId': 'port-two',
              'observedAt': verifiedAt,
              'verificationStatus': 'verified',
            },
          ],
        ),
      ]),
    );

    final station = mapper.toDomain(catalog.features.single);
    final connectors = station.chargingPoints!.single.connectors!;
    final evidence = station.attributeEvidence;
    final observations = station.availabilityObservations;

    expect(connectors.map((connector) => connector.id), [
      'port-one',
      'port-two',
    ]);
    expect(connectors.map((connector) => connector.type), [
      ConnectorType.type2,
      ConnectorType.type2,
    ]);
    expect(connectors.map((connector) => connector.maxPowerKw), [7.4, 11.0]);
    expect(station.sources.map((source) => source.sourceName), [
      'Fixture operator',
      'Fixture directory',
    ]);
    expect(evidence, hasLength(4));
    expect(evidence.map((record) => record.connectorId), [
      'port-one',
      'port-one',
      'port-two',
      'port-two',
    ]);
    expect(
      evidence.every(
        (record) => identical(record.sourceRecord, station.sources.first),
      ),
      isTrue,
    );
    expect(observations, hasLength(2));
    expect(observations.first.connectorId, isNull);
    expect(observations.first.availability, ConnectorAvailability.available);
    expect(observations.last.connectorId, 'port-two');
    expect(observations.last.availability, ConnectorAvailability.outOfService);
    expect(
      observations.every(
        (record) => identical(record.sourceRecord, station.sources.first),
      ),
      isTrue,
    );
  });

  test(
    'retains unverified availability and does not promote legacy values',
    () {
      final catalog = ChargingStationCatalogModel.decode(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'legacy-availability-fixture',
            chargingPoints: [
              {
                'id': 'legacy-point',
                'availability': 'outOfService',
                'availabilityObservedAt': '2026-08-10T12:00:00Z',
                'connectors': [
                  {
                    'type': 'type2',
                    'availability': 'outOfService',
                    'availabilityObservedAt': '2026-08-10T12:00:00Z',
                  },
                ],
              },
            ],
            sources: [
              {
                'sourceName': 'Legacy source without stable ID',
                'importedAt': '2026-08-10T11:00:00Z',
              },
            ],
          ),
        ]),
      );

      final station = mapper.toDomain(catalog.features.single);
      expect(
        station.chargingPoints!.single.availability,
        ConnectorAvailability.outOfService,
      );
      expect(
        station.chargingPoints!.single.connectors!.single.availability,
        ConnectorAvailability.outOfService,
      );
      expect(station.availabilityObservations, isEmpty);
      expect(station.attributeEvidence, isEmpty);
    },
  );

  test('keeps observations without verification explicitly unverified', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'unverified-observation-fixture',
          sources: [
            {
              'id': 'unverified-source',
              'sourceName': 'Unverified source',
              'importedAt': '2026-08-10T11:00:00Z',
            },
          ],
          chargingPoints: [
            {
              'id': 'unverified-point',
              'connectors': [
                {
                  'id': 'unverified-connector',
                  'type': 'type2',
                  'maxPowerKw': 7.4,
                },
              ],
            },
          ],
          attributeEvidence: [
            {
              'attribute': 'connectorPower',
              'sourceId': 'unverified-source',
              'connectorId': 'unverified-connector',
            },
          ],
          availabilityObservations: [
            {
              'availability': 'available',
              'sourceId': 'unverified-source',
              'observedAt': '2026-08-10T12:00:00Z',
            },
          ],
        ),
      ]),
    );
    final station = mapper.toDomain(catalog.features.single);
    final observation = station.availabilityObservations.single;

    expect(
      observation.verificationStatus,
      StationVerificationStatus.unverified,
    );
    expect(
      observation.sourceRecord.verificationStatus,
      StationVerificationStatus.unverified,
    );
    expect(identical(observation.sourceRecord, station.sources.single), isTrue);
    expect(
      station.attributeEvidence.single.verificationStatus,
      StationVerificationStatus.unverified,
    );
    expect(
      identical(
        station.attributeEvidence.single.sourceRecord,
        station.sources.single,
      ),
      isTrue,
    );
  });

  test('rejects unresolved source and connector evidence references', () {
    final sourceReference = chargingStationCatalog([
      chargingStationFeature(
        id: 'bad-source-reference',
        sources: [
          {
            'id': 'actual-source',
            'sourceName': 'Fixture source',
            'importedAt': '2026-08-10T11:00:00Z',
          },
        ],
        chargingPoints: [
          {
            'id': 'point-one',
            'connectors': [
              {'id': 'connector-one', 'type': 'type2'},
            ],
          },
        ],
        attributeEvidence: [
          {
            'attribute': 'connectorType',
            'sourceId': 'missing-source',
            'connectorId': 'connector-one',
            'verificationStatus': 'verified',
          },
        ],
      ),
    ]);
    final connectorReference = chargingStationCatalog([
      chargingStationFeature(
        id: 'bad-connector-reference',
        sources: [
          {
            'id': 'actual-source',
            'sourceName': 'Fixture source',
            'importedAt': '2026-08-10T11:00:00Z',
          },
        ],
        chargingPoints: [
          {
            'id': 'point-one',
            'connectors': [
              {'id': 'connector-one', 'type': 'type2'},
            ],
          },
        ],
        attributeEvidence: [
          {
            'attribute': 'connectorPower',
            'sourceId': 'actual-source',
            'connectorId': 'missing-connector',
            'verificationStatus': 'verified',
          },
        ],
      ),
    ]);
    final observationWithoutSource = chargingStationCatalog([
      chargingStationFeature(
        id: 'observation-without-source',
        sources: [
          {
            'sourceName': 'Legacy source without ID',
            'importedAt': '2026-08-10T11:00:00Z',
          },
        ],
        availabilityObservations: [
          {
            'availability': 'available',
            'sourceId': 'not-present',
            'observedAt': '2026-08-10T12:00:00Z',
          },
        ],
      ),
    ]);
    final observationWithUnknownConnector = chargingStationCatalog([
      chargingStationFeature(
        id: 'observation-with-unknown-connector',
        sources: [
          {
            'id': 'actual-source',
            'sourceName': 'Fixture source',
            'importedAt': '2026-08-10T11:00:00Z',
          },
        ],
        chargingPoints: [
          {
            'id': 'point-one',
            'connectors': [
              {'id': 'actual-connector', 'type': 'type2'},
            ],
          },
        ],
        availabilityObservations: [
          {
            'availability': 'available',
            'sourceId': 'actual-source',
            'connectorId': 'missing-connector',
            'observedAt': '2026-08-10T12:00:00Z',
          },
        ],
      ),
    ]);
    final coordinateEvidenceWithoutSource = chargingStationCatalog([
      chargingStationFeature(
        id: 'coordinate-evidence-without-source',
        sources: [
          {
            'id': 'actual-source',
            'sourceName': 'Fixture source',
            'importedAt': '2026-08-10T11:00:00Z',
          },
        ],
        attributeEvidence: [
          {
            'attribute': 'coordinates',
            'sourceId': 'missing-source',
            'verificationStatus': 'verified',
            'verifiedAt': '2026-08-10T12:00:00Z',
            'coordinateValue': [-78.5, -0.2],
          },
        ],
      ),
    ]);

    for (final source in [
      sourceReference,
      connectorReference,
      observationWithoutSource,
      observationWithUnknownConnector,
      coordinateEvidenceWithoutSource,
    ]) {
      expect(
        () => ChargingStationCatalogModel.decode(source),
        throwsA(isA<ChargingStationDataFormatException>()),
      );
    }
  });

  test(
    'maps coordinate evidence to its source without conflating infrastructure',
    () {
      final catalog = ChargingStationCatalogModel.decode(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'coordinate-evidence-fixture',
            sources: [
              {
                'id': 'coordinate-source',
                'sourceName': 'Coordinate source',
                'importedAt': '2026-08-10T11:00:00Z',
              },
            ],
            attributeEvidence: [
              {
                'attribute': 'coordinates',
                'sourceId': 'coordinate-source',
                'verificationStatus': 'verified',
                'verifiedAt': '2026-08-10T12:00:00Z',
                'coordinateValue': [-78.5, -0.2],
              },
            ],
          ),
        ]),
      );

      final station = mapper.toDomain(catalog.features.single);
      final evidence = station.attributeEvidence.single;

      expect(evidence.attribute.name, 'coordinates');
      expect(evidence.sourceRecord, same(station.sources.single));
      expect(evidence.verificationStatus.name, 'verified');
      expect(evidence.verifiedAt, DateTime.utc(2026, 8, 10, 12));
      expect(evidence.coordinateValue, station.coordinates);
    },
  );

  test('requires coordinate evidence to provide status and date', () {
    final baseSource = [
      {
        'id': 'coordinate-source',
        'sourceName': 'Coordinate source',
        'importedAt': '2026-08-10T11:00:00Z',
      },
    ];
    final withoutStatus = chargingStationCatalog([
      chargingStationFeature(
        id: 'coordinate-evidence-without-status',
        sources: baseSource,
        attributeEvidence: [
          {
            'attribute': 'coordinates',
            'sourceId': 'coordinate-source',
            'verifiedAt': '2026-08-10T12:00:00Z',
            'coordinateValue': [-78.5, -0.2],
          },
        ],
      ),
    ]);
    final withoutDate = chargingStationCatalog([
      chargingStationFeature(
        id: 'coordinate-evidence-without-date',
        sources: baseSource,
        attributeEvidence: [
          {
            'attribute': 'coordinates',
            'sourceId': 'coordinate-source',
            'verificationStatus': 'verified',
            'coordinateValue': [-78.5, -0.2],
          },
        ],
      ),
    ]);

    for (final source in [withoutStatus, withoutDate]) {
      expect(
        () => ChargingStationCatalogModel.decode(source),
        throwsA(isA<ChargingStationDataFormatException>()),
      );
    }
  });

  test(
    'binds coordinate evidence to geometry and rejects irrelevant values',
    () {
      final sourceRecords = [
        {
          'id': 'coordinate-source',
          'sourceName': 'Coordinate source',
          'importedAt': '2026-08-10T11:00:00Z',
        },
      ];
      final mismatchedGeometry = ChargingStationCatalogModel.decode(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'coordinate-evidence-mismatch',
            sources: sourceRecords,
            attributeEvidence: [
              {
                'attribute': 'coordinates',
                'sourceId': 'coordinate-source',
                'verificationStatus': 'verified',
                'verifiedAt': '2026-08-10T12:00:00Z',
                'coordinateValue': [-78.5001, -0.2],
              },
            ],
          ),
        ]),
      );
      final coordinateEvidenceWithoutValue = chargingStationCatalog([
        chargingStationFeature(
          id: 'coordinate-evidence-without-value',
          sources: sourceRecords,
          attributeEvidence: [
            {
              'attribute': 'coordinates',
              'sourceId': 'coordinate-source',
              'verificationStatus': 'verified',
              'verifiedAt': '2026-08-10T12:00:00Z',
            },
          ],
        ),
      ]);
      final connectorEvidenceWithCoordinates = chargingStationCatalog([
        chargingStationFeature(
          id: 'connector-evidence-with-coordinate-value',
          sources: sourceRecords,
          connectorSummaries: [
            {'id': 'connector-one', 'type': 'type2'},
          ],
          attributeEvidence: [
            {
              'attribute': 'connectorType',
              'sourceId': 'coordinate-source',
              'connectorId': 'connector-one',
              'verificationStatus': 'verified',
              'verifiedAt': '2026-08-10T12:00:00Z',
              'coordinateValue': [-78.5, -0.2],
            },
          ],
        ),
      ]);

      expect(
        () => mapper.toDomain(mismatchedGeometry.features.single),
        throwsA(
          isA<ChargingStationDataFormatException>().having(
            (error) => error.fieldPath,
            'fieldPath',
            'features.properties.attributeEvidence[0].coordinateValue',
          ),
        ),
      );
      expect(
        () =>
            ChargingStationCatalogModel.decode(coordinateEvidenceWithoutValue),
        throwsA(isA<ChargingStationDataFormatException>()),
      );
      expect(
        () => ChargingStationCatalogModel.decode(
          connectorEvidenceWithCoordinates,
        ),
        throwsA(isA<ChargingStationDataFormatException>()),
      );
    },
  );

  test('rejects malformed evidence and observation dates or states', () {
    final malformedEvidence = chargingStationCatalog([
      chargingStationFeature(
        id: 'malformed-evidence-fixture',
        sources: [
          {
            'id': 'verified-source',
            'sourceName': 'Verified source',
            'importedAt': '2026-08-10T11:00:00Z',
            'lastVerifiedAt': '2026-08-10T12:00:00Z',
            'verificationStatus': 'verified',
          },
        ],
        chargingPoints: [
          {
            'id': 'point-one',
            'connectors': [
              {'id': 'connector-one', 'type': 'type2', 'maxPowerKw': 7.4},
            ],
          },
        ],
        attributeEvidence: [
          {
            'attribute': 'connectorPower',
            'sourceId': 'verified-source',
            'connectorId': 'connector-one',
            'verificationStatus': 'approved-but-not-an-enum',
            'verifiedAt': 'invalid-date',
          },
        ],
      ),
    ]);
    final unknownObservationState = chargingStationCatalog([
      chargingStationFeature(
        id: 'unknown-observation-state-fixture',
        sources: [
          {
            'id': 'source-one',
            'sourceName': 'Source one',
            'importedAt': '2026-08-10T11:00:00Z',
          },
        ],
        availabilityObservations: [
          {
            'availability': 'unknown',
            'sourceId': 'source-one',
            'observedAt': '2026-08-10T12:00:00Z',
          },
        ],
      ),
    ]);
    final unknownEvidenceStatus = chargingStationCatalog([
      chargingStationFeature(
        id: 'unknown-evidence-status-fixture',
        sources: [
          {
            'id': 'verified-source',
            'sourceName': 'Verified source',
            'importedAt': '2026-08-10T11:00:00Z',
            'lastVerifiedAt': '2026-08-10T12:00:00Z',
            'verificationStatus': 'verified',
          },
        ],
        chargingPoints: [
          {
            'id': 'point-one',
            'connectors': [
              {'id': 'connector-one', 'type': 'type2', 'maxPowerKw': 7.4},
            ],
          },
        ],
        attributeEvidence: [
          {
            'attribute': 'connectorPower',
            'sourceId': 'verified-source',
            'connectorId': 'connector-one',
            'verificationStatus': 'approved-but-not-an-enum',
            'verifiedAt': '2026-08-10T12:00:00Z',
          },
        ],
      ),
    ]);

    expect(
      () => mapper.toDomain(
        ChargingStationCatalogModel.decode(malformedEvidence).features.single,
      ),
      throwsA(isA<ChargingStationDataFormatException>()),
    );
    expect(
      () => mapper.toDomain(
        ChargingStationCatalogModel.decode(unknownObservationState)
            .features
            .single,
      ),
      throwsA(isA<ChargingStationDataFormatException>()),
    );
    expect(
      () => mapper.toDomain(
        ChargingStationCatalogModel.decode(unknownEvidenceStatus)
            .features
            .single,
      ),
      throwsA(isA<ChargingStationDataFormatException>()),
    );
  });

  test('rejects repeated source, connector and charging point IDs', () {
    final duplicateSources = chargingStationFeature(
      id: 'duplicate-source-id',
      sources: [
        {
          'id': 'same-source',
          'sourceName': 'Source one',
          'importedAt': '2026-08-10T11:00:00Z',
        },
        {
          'id': 'same-source',
          'sourceName': 'Source two',
          'importedAt': '2026-08-10T11:00:00Z',
        },
      ],
    );
    final duplicateConnectors = chargingStationFeature(
      id: 'duplicate-connector-id',
      chargingPoints: [
        {
          'id': 'point-one',
          'connectors': [
            {'id': 'same-connector', 'type': 'type2'},
            {'id': 'same-connector', 'type': 'type2'},
          ],
        },
      ],
    );
    final duplicatePoints = chargingStationFeature(
      id: 'duplicate-point-id',
      chargingPoints: [
        {'id': 'same-point'},
        {'id': 'same-point'},
      ],
    );

    for (final feature in [
      duplicateSources,
      duplicateConnectors,
      duplicatePoints,
    ]) {
      expect(
        () => ChargingStationCatalogModel.decode(
          chargingStationCatalog([feature]),
        ),
        throwsA(
          isA<ChargingStationDataFormatException>()
              .having(
                (error) => error.errorType,
                'errorType',
                ChargingStationDataErrorType.duplicateId,
              )
              .having((error) => error.featureId, 'featureId', feature['id']),
        ),
      );
    }
  });

  test(
    'maps legacy access confirmation without inferring customer-only access',
    () {
      final catalog = ChargingStationCatalogModel.decode(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'legacy-public',
            publicAccessConfirmed: true,
          ),
          chargingStationFeature(
            id: 'legacy-false',
            publicAccessConfirmed: false,
          ),
          chargingStationFeature(
            id: 'legacy-null',
            publicAccessConfirmed: null,
          ),
          chargingStationFeature(
            id: 'legacy-missing',
            includeAccessConfirmation: false,
          ),
        ]),
      );
      final stations = catalog.features.map(mapper.toDomain).toList();

      expect(stations[0].accessType, ChargingStationAccessType.public);
      expect(stations[1].accessType, ChargingStationAccessType.unknown);
      expect(stations[2].accessType, ChargingStationAccessType.unknown);
      expect(stations[3].accessType, ChargingStationAccessType.unknown);
      expect(
        stations.every((station) => station.establishmentType == null),
        isTrue,
      );
    },
  );

  test(
    'maps explicit establishment, access and infrastructure verification',
    () {
      final verifiedAt = DateTime.utc(2026, 2, 3, 12);
      final catalog = ChargingStationCatalogModel.decode(
        chargingStationCatalog([
          chargingStationFeature(
            id: 'expanded-domain-fixture',
            publicAccessConfirmed: false,
            establishmentType: 'hotel',
            includeEstablishmentType: true,
            accessType: 'customersOnly',
            includeAccessType: true,
            infrastructureVerificationStatus: 'confirmed',
            includeInfrastructureVerificationStatus: true,
            infrastructureVerificationAt: verifiedAt.toIso8601String(),
            includeInfrastructureVerificationAt: true,
          ),
        ]),
      );
      final station = mapper.toDomain(catalog.features.single);

      expect(station.establishmentType, ChargingEstablishmentType.hotel);
      expect(station.accessType, ChargingStationAccessType.customersOnly);
      expect(
        station.infrastructureVerificationStatus,
        InfrastructureVerificationStatus.confirmed,
      );
      expect(station.infrastructureVerificationAt, verifiedAt);
      expect(station.chargingPoints, isNull);
    },
  );

  test('defaults omitted infrastructure verification to pending', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([chargingStationFeature(id: 'pending-fixture')]),
    );
    final station = mapper.toDomain(catalog.features.single);

    expect(
      station.infrastructureVerificationStatus,
      InfrastructureVerificationStatus.pending,
    );
    expect(station.infrastructureVerificationAt, isNull);
  });

  test('maps a dated notConfirmed infrastructure assessment', () {
    final verifiedAt = DateTime.utc(2026, 3, 4, 9, 30);
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'not-confirmed-fixture',
          infrastructureVerificationStatus: 'notConfirmed',
          includeInfrastructureVerificationStatus: true,
          infrastructureVerificationAt: verifiedAt.toIso8601String(),
          includeInfrastructureVerificationAt: true,
        ),
      ]),
    );
    final station = mapper.toDomain(catalog.features.single);

    expect(
      station.infrastructureVerificationStatus,
      InfrastructureVerificationStatus.notConfirmed,
    );
    expect(station.infrastructureVerificationAt, verifiedAt);
  });

  test('rejects unknown enum values and inconsistent verification dates', () {
    final unknownEstablishment = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'bad-establishment',
          establishmentType: 'unknownFutureType',
          includeEstablishmentType: true,
        ),
      ]),
    );
    expect(
      () => mapper.toDomain(unknownEstablishment.features.single),
      throwsA(
        isA<ChargingStationDataFormatException>()
            .having(
              (error) => error.featureId,
              'featureId',
              'bad-establishment',
            )
            .having(
              (error) => error.fieldPath,
              'fieldPath',
              contains('establishmentType'),
            ),
      ),
    );

    final unknownAccess = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'bad-access',
          accessType: 'restrictedUnknown',
          includeAccessType: true,
        ),
      ]),
    );
    expect(
      () => mapper.toDomain(unknownAccess.features.single),
      throwsA(
        isA<ChargingStationDataFormatException>()
            .having((error) => error.featureId, 'featureId', 'bad-access')
            .having(
              (error) => error.fieldPath,
              'fieldPath',
              contains('accessType'),
            ),
      ),
    );

    final unknownInfrastructureStatus = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'bad-infrastructure-status',
          infrastructureVerificationStatus: 'operational',
          includeInfrastructureVerificationStatus: true,
        ),
      ]),
    );
    expect(
      () => mapper.toDomain(unknownInfrastructureStatus.features.single),
      throwsA(
        isA<ChargingStationDataFormatException>()
            .having(
              (error) => error.featureId,
              'featureId',
              'bad-infrastructure-status',
            )
            .having(
              (error) => error.fieldPath,
              'fieldPath',
              contains('infrastructureVerificationStatus'),
            ),
      ),
    );

    final noVerificationDate = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'missing-verification-date',
          infrastructureVerificationStatus: 'confirmed',
          includeInfrastructureVerificationStatus: true,
        ),
      ]),
    );
    expect(
      () => mapper.toDomain(noVerificationDate.features.single),
      throwsA(
        isA<ChargingStationDataFormatException>()
            .having(
              (error) => error.featureId,
              'featureId',
              'missing-verification-date',
            )
            .having(
              (error) => error.fieldPath,
              'fieldPath',
              contains('infrastructureVerificationAt'),
            ),
      ),
    );

    final pendingWithDate = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'pending-with-date',
          infrastructureVerificationStatus: 'pending',
          includeInfrastructureVerificationStatus: true,
          infrastructureVerificationAt: '2026-02-03T12:00:00Z',
          includeInfrastructureVerificationAt: true,
        ),
      ]),
    );
    expect(
      () => mapper.toDomain(pendingWithDate.features.single),
      throwsA(
        isA<ChargingStationDataFormatException>()
            .having(
              (error) => error.featureId,
              'featureId',
              'pending-with-date',
            )
            .having(
              (error) => error.fieldPath,
              'fieldPath',
              contains('infrastructureVerificationAt'),
            ),
      ),
    );
  });

  test('rejects invalid WGS84 coordinates through the Domain value object', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([chargingStationFeature(latitude: 91)]),
    );

    expect(
      () => mapper.toDomain(catalog.features.single),
      throwsFormatException,
    );
  });
}
