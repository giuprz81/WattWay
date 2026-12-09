import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_availability_observation.dart';
import 'package:wattway/domain/entities/charging_establishment_type.dart';
import 'package:wattway/domain/entities/charging_point.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_attribute_evidence.dart';
import 'package:wattway/domain/entities/station_source_record.dart';

void main() {
  final importedAt = DateTime.utc(2026, 1, 1);

  StationSourceRecord source({
    StationVerificationStatus status = StationVerificationStatus.unverified,
    DateTime? lastVerifiedAt,
  }) => StationSourceRecord(
    sourceName: 'Fixture source',
    externalId: 'fixture-1',
    licenseReference: 'Fixture test terms',
    importedAt: importedAt,
    lastVerifiedAt: lastVerifiedAt,
    verificationStatus: status,
  );

  test(
    'station identity is its internal ID and optional data can be unknown',
    () {
      final station = ChargingStation(
        id: 'station-1',
        countryCode: 'ec',
        sources: [source()],
        coordinates: GeoCoordinate(latitude: -0.2, longitude: -78.5),
      );
      final sameIdentity = ChargingStation(
        id: 'station-1',
        countryCode: 'EC',
        sources: [source()],
        name: 'Different descriptive value',
      );

      expect(station, sameIdentity);
      expect(station.hashCode, sameIdentity.hashCode);
      expect(station.countryCode, 'EC');
      expect(station.name, isNull);
      expect(station.openingHours, isNull);
      expect(station.establishmentType, isNull);
      expect(station.accessType, ChargingStationAccessType.unknown);
      expect(
        station.infrastructureVerificationStatus,
        InfrastructureVerificationStatus.pending,
      );
      expect(station.infrastructureVerificationAt, isNull);
      expect(station.verificationStatus, StationVerificationStatus.unverified);
    },
  );

  test('supports each establishment and access classification', () {
    expect(ChargingEstablishmentType.values, [
      ChargingEstablishmentType.dedicatedStation,
      ChargingEstablishmentType.shoppingMall,
      ChargingEstablishmentType.supermarket,
      ChargingEstablishmentType.hotel,
      ChargingEstablishmentType.parking,
      ChargingEstablishmentType.dealership,
      ChargingEstablishmentType.other,
    ]);
    expect(ChargingStationAccessType.values, [
      ChargingStationAccessType.public,
      ChargingStationAccessType.customersOnly,
      ChargingStationAccessType.unknown,
    ]);

    for (final type in ChargingEstablishmentType.values) {
      final station = ChargingStation(
        id: 'station-${type.name}',
        countryCode: 'EC',
        sources: [source()],
        establishmentType: type,
        accessType: ChargingStationAccessType.customersOnly,
        accessConditions: 'Access information fixture',
      );
      expect(station.establishmentType, type);
      expect(station.accessType, ChargingStationAccessType.customersOnly);
      expect(station.accessConditions, 'Access information fixture');
    }
  });

  test(
    'keeps infrastructure verification separate from source and operation',
    () {
      final verifiedAt = DateTime.utc(2026, 2, 3, 12);
      final point = ChargingPoint(id: 'point-fixture');
      final station = ChargingStation(
        id: 'station-infrastructure-fixture',
        countryCode: 'EC',
        sources: [source()],
        chargingPoints: [point],
        infrastructureVerificationStatus:
            InfrastructureVerificationStatus.confirmed,
        infrastructureVerificationAt: verifiedAt,
      );

      expect(
        station.infrastructureVerificationStatus,
        InfrastructureVerificationStatus.confirmed,
      );
      expect(station.infrastructureVerificationAt, verifiedAt);
      expect(station.verificationStatus, StationVerificationStatus.unverified);
      expect(point.availability, ConnectorAvailability.unknown);
      expect(point.availabilityObservedAt, isNull);

      final notConfirmedStation = ChargingStation(
        id: 'station-not-confirmed-fixture',
        countryCode: 'EC',
        sources: [source()],
        infrastructureVerificationStatus:
            InfrastructureVerificationStatus.notConfirmed,
        infrastructureVerificationAt: verifiedAt,
      );
      expect(
        notConfirmedStation.infrastructureVerificationStatus,
        InfrastructureVerificationStatus.notConfirmed,
      );
      expect(notConfirmedStation.infrastructureVerificationAt, verifiedAt);

      final pendingStation = ChargingStation(
        id: 'station-pending-fixture',
        countryCode: 'EC',
        sources: [source()],
        infrastructureVerificationStatus:
            InfrastructureVerificationStatus.pending,
      );
      expect(
        pendingStation.infrastructureVerificationStatus,
        InfrastructureVerificationStatus.pending,
      );
      expect(pendingStation.infrastructureVerificationAt, isNull);
    },
  );

  test(
    'requires dates only for resolved infrastructure verification states',
    () {
      expect(
        () => ChargingStation(
          id: 'confirmed-without-date',
          countryCode: 'EC',
          sources: [source()],
          infrastructureVerificationStatus:
              InfrastructureVerificationStatus.confirmed,
        ),
        throwsArgumentError,
      );
      expect(
        () => ChargingStation(
          id: 'not-confirmed-without-date',
          countryCode: 'EC',
          sources: [source()],
          infrastructureVerificationStatus:
              InfrastructureVerificationStatus.notConfirmed,
        ),
        throwsArgumentError,
      );
      expect(
        () => ChargingStation(
          id: 'pending-with-date',
          countryCode: 'EC',
          sources: [source()],
          infrastructureVerificationAt: importedAt,
        ),
        throwsArgumentError,
      );
    },
  );

  test('keeps aggregate connector counts separate from physical points', () {
    final station = ChargingStation(
      id: 'station-2',
      countryCode: 'EC',
      sources: [source()],
      connectorSummaries: [
        StationConnector(type: ConnectorType.ccs2, quantity: 4),
      ],
      chargingPoints: null,
    );

    expect(station.chargingPoints, isNull);
    expect(station.connectorSummaries!.single.quantity, 4);
    expect(station.connectorSummaries!.single.type, ConnectorType.ccs2);
  });

  test('preserves a physical point and its connector independently', () {
    final point = ChargingPoint(
      id: 'point-fixture-1',
      connectors: [
        StationConnector(
          type: null,
          sourceTypeLabel: 'Unmapped fixture connector',
          maxPowerKw: 50,
        ),
      ],
    );
    final station = ChargingStation(
      id: 'station-3',
      countryCode: 'EC',
      sources: [source()],
      chargingPoints: [point],
    );

    expect(station.chargingPoints!.single, same(point));
    expect(
      station.chargingPoints!.single.connectors!.single.sourceTypeLabel,
      'Unmapped fixture connector',
    );
    expect(station.connectorSummaries, isNull);
  });

  test('retains attribute evidence linked to owned source and connector', () {
    final verifiedSource = source(
      status: StationVerificationStatus.verified,
      lastVerifiedAt: importedAt,
    );
    final connector = StationConnector(
      id: 'connector-a',
      type: ConnectorType.type2,
      maxPowerKw: 22,
    );
    final evidence = StationAttributeEvidence(
      attribute: StationAttribute.connectorPower,
      sourceRecord: verifiedSource,
      verificationStatus: StationVerificationStatus.verified,
      verifiedAt: importedAt,
      connectorId: connector.id,
    );
    final station = ChargingStation(
      id: 'evidence-owned',
      countryCode: 'EC',
      sources: [verifiedSource],
      connectorSummaries: [connector],
      attributeEvidence: [evidence],
    );

    expect(station.attributeEvidence.single, same(evidence));
    expect(station.attributeEvidence.single.sourceRecord, same(verifiedSource));
    expect(station.attributeEvidence.single.connectorId, connector.id);
  });

  test('retains coordinate evidence linked to an owned source and date', () {
    final coordinate = GeoCoordinate(latitude: -0.2, longitude: -78.5);
    final verifiedSource = source(
      status: StationVerificationStatus.verified,
      lastVerifiedAt: importedAt,
    );
    final evidence = StationAttributeEvidence(
      attribute: StationAttribute.coordinates,
      sourceRecord: verifiedSource,
      verificationStatus: StationVerificationStatus.verified,
      verifiedAt: importedAt,
      coordinateValue: coordinate,
    );
    final station = ChargingStation(
      id: 'coordinate-evidence',
      countryCode: 'EC',
      sources: [verifiedSource],
      coordinates: coordinate,
      attributeEvidence: [evidence],
    );

    expect(
      station.attributeEvidence.single.attribute,
      StationAttribute.coordinates,
    );
    expect(station.attributeEvidence.single.sourceRecord, same(verifiedSource));
    expect(station.attributeEvidence.single.verifiedAt, importedAt);
  });

  test('requires coordinate evidence date and actual station coordinates', () {
    final ownedSource = source();
    expect(
      () => StationAttributeEvidence(
        attribute: StationAttribute.coordinates,
        sourceRecord: ownedSource,
        verificationStatus: StationVerificationStatus.verified,
        coordinateValue: GeoCoordinate(latitude: -0.2, longitude: -78.5),
      ),
      throwsArgumentError,
    );

    expect(
      () => StationAttributeEvidence(
        attribute: StationAttribute.coordinates,
        sourceRecord: ownedSource,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: importedAt,
      ),
      throwsArgumentError,
    );

    expect(
      () => StationAttributeEvidence(
        attribute: StationAttribute.access,
        sourceRecord: ownedSource,
        verificationStatus: StationVerificationStatus.verified,
        coordinateValue: GeoCoordinate(latitude: -0.2, longitude: -78.5),
      ),
      throwsArgumentError,
    );

    final evidence = StationAttributeEvidence(
      attribute: StationAttribute.coordinates,
      sourceRecord: ownedSource,
      verificationStatus: StationVerificationStatus.unverified,
      verifiedAt: importedAt,
      coordinateValue: GeoCoordinate(latitude: -0.2, longitude: -78.5),
    );
    expect(
      () => ChargingStation(
        id: 'coordinate-evidence-without-coordinate',
        countryCode: 'EC',
        sources: [ownedSource],
        attributeEvidence: [evidence],
      ),
      throwsArgumentError,
    );
  });

  test('all coordinate evidence must match the station coordinate exactly', () {
    final ownedSource = source();
    final stationCoordinate = GeoCoordinate(latitude: -0.2, longitude: -78.5);
    final matchingEvidence = [
      for (final status in [
        StationVerificationStatus.verified,
        StationVerificationStatus.stale,
        StationVerificationStatus.disputed,
        StationVerificationStatus.unverified,
      ])
        StationAttributeEvidence(
          attribute: StationAttribute.coordinates,
          sourceRecord: ownedSource,
          verificationStatus: status,
          verifiedAt: importedAt,
          coordinateValue: stationCoordinate,
        ),
    ];

    final station = ChargingStation(
      id: 'multiple-matching-coordinate-evidence',
      countryCode: 'EC',
      sources: [ownedSource],
      coordinates: stationCoordinate,
      attributeEvidence: matchingEvidence,
    );
    expect(station.attributeEvidence, hasLength(4));

    final contradictoryEvidence = StationAttributeEvidence(
      attribute: StationAttribute.coordinates,
      sourceRecord: ownedSource,
      verificationStatus: StationVerificationStatus.verified,
      verifiedAt: importedAt,
      coordinateValue: GeoCoordinate(latitude: -0.21, longitude: -78.5),
    );
    expect(
      () => ChargingStation(
        id: 'contradictory-coordinate-evidence',
        countryCode: 'EC',
        sources: [ownedSource],
        coordinates: stationCoordinate,
        attributeEvidence: [matchingEvidence.first, contradictoryEvidence],
      ),
      throwsArgumentError,
    );
  });

  test('infrastructure evidence remains distinct from coordinate evidence', () {
    final ownedSource = source();
    final evidence = StationAttributeEvidence(
      attribute: StationAttribute.infrastructure,
      sourceRecord: ownedSource,
      verificationStatus: StationVerificationStatus.verified,
      verifiedAt: importedAt,
    );
    final station = ChargingStation(
      id: 'infrastructure-is-not-coordinate-evidence',
      countryCode: 'EC',
      sources: [ownedSource],
      coordinates: GeoCoordinate(latitude: -0.2, longitude: -78.5),
      attributeEvidence: [evidence],
    );

    expect(
      station.attributeEvidence.single.attribute,
      StationAttribute.infrastructure,
    );
    expect(
      station.attributeEvidence.any(
        (item) => item.attribute == StationAttribute.coordinates,
      ),
      isFalse,
    );
  });

  test(
    'rejects evidence that references a source not owned by the station',
    () {
      final ownedSource = source();
      final foreignSource = source();
      final evidence = StationAttributeEvidence(
        attribute: StationAttribute.infrastructure,
        sourceRecord: foreignSource,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: importedAt,
      );

      expect(
        () => ChargingStation(
          id: 'foreign-source-evidence',
          countryCode: 'EC',
          sources: [ownedSource],
          attributeEvidence: [evidence],
        ),
        throwsArgumentError,
      );
    },
  );

  test('rejects connector evidence that references a connector not owned by the station', () {
    final ownedSource = source();
    final ownedConnector = StationConnector(
      id: 'owned-connector',
      type: ConnectorType.type2,
    );
    final evidence = StationAttributeEvidence(
      attribute: StationAttribute.connectorType,
      sourceRecord: ownedSource,
      verificationStatus: StationVerificationStatus.verified,
      verifiedAt: importedAt,
      connectorId: 'foreign-connector',
    );

    expect(
      () => ChargingStation(
        id: 'foreign-connector-evidence',
        countryCode: 'EC',
        sources: [ownedSource],
        connectorSummaries: [ownedConnector],
        attributeEvidence: [evidence],
      ),
      throwsArgumentError,
    );
  });

  test('requires connector references only for connector attributes', () {
    expect(
      () => StationAttributeEvidence(
        attribute: StationAttribute.connectorPower,
        sourceRecord: source(),
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: importedAt,
      ),
      throwsArgumentError,
    );
    expect(
      () => StationAttributeEvidence(
        attribute: StationAttribute.access,
        sourceRecord: source(),
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: importedAt,
        connector: StationConnector(type: ConnectorType.type2),
      ),
      throwsArgumentError,
    );
  });

  test('rejects empty and duplicate connector IDs within one station', () {
    expect(() => StationConnector(id: '  '), throwsArgumentError);

    final first = StationConnector(id: 'connector-1');
    final duplicate = StationConnector(id: 'connector-1');
    expect(
      () => ChargingStation(
        id: 'duplicate-connector-id',
        countryCode: 'EC',
        sources: [source()],
        connectorSummaries: [first, duplicate],
      ),
      throwsArgumentError,
    );
  });

  test('rejects duplicate charging point IDs within one station', () {
    expect(
      () => ChargingStation(
        id: 'duplicate-points',
        countryCode: 'EC',
        sources: [source()],
        chargingPoints: [
          ChargingPoint(id: 'point-1'),
          ChargingPoint(id: 'point-1'),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('keeps legacy connectors without inventing an identity', () {
    expect(StationConnector(type: ConnectorType.type2).id, isNull);
  });

  test(
    'connector evidence follows the stable ID across object replacement',
    () {
      final verifiedSource = source(
        status: StationVerificationStatus.verified,
        lastVerifiedAt: importedAt,
      );
      final firstVersion = StationConnector(
        id: 'physical-connector-7',
        type: ConnectorType.type2,
        maxPowerKw: 7.4,
      );
      final evidence = StationAttributeEvidence(
        attribute: StationAttribute.connectorPower,
        sourceRecord: verifiedSource,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: importedAt,
        connectorId: 'physical-connector-7',
      );
      final firstStation = ChargingStation(
        id: 'connector-replacement',
        countryCode: 'EC',
        sources: [verifiedSource],
        connectorSummaries: [firstVersion],
        attributeEvidence: [evidence],
      );

      final replacement = StationConnector(
        id: 'physical-connector-7',
        type: ConnectorType.type2,
        maxPowerKw: 11,
      );
      final replacedStation = ChargingStation(
        id: firstStation.id,
        countryCode: firstStation.countryCode,
        sources: firstStation.sources,
        connectorSummaries: [replacement],
        attributeEvidence: firstStation.attributeEvidence,
      );

      expect(replacedStation.connectorSummaries!.single.id, firstVersion.id);
      expect(
        replacedStation.attributeEvidence.single.connectorId,
        replacement.id,
      );
    },
  );

  test('rejects availability observations with a foreign source', () {
    final ownedSource = source();
    final foreignSource = source();
    final connector = StationConnector(
      id: 'owned-connector',
      type: ConnectorType.type2,
    );
    final observation = ChargingAvailabilityObservation(
      availability: ConnectorAvailability.available,
      observedAt: importedAt,
      sourceRecord: foreignSource,
      verificationStatus: StationVerificationStatus.verified,
      connectorId: connector.id,
    );

    expect(
      () => ChargingStation(
        id: 'foreign-availability-observation',
        countryCode: 'EC',
        sources: [ownedSource],
        connectorSummaries: [connector],
        availabilityObservations: [observation],
      ),
      throwsArgumentError,
    );
  });

  test('rejects availability observations for an unknown connector ID', () {
    final ownedSource = source();
    final observation = ChargingAvailabilityObservation(
      availability: ConnectorAvailability.available,
      observedAt: importedAt,
      sourceRecord: ownedSource,
      verificationStatus: StationVerificationStatus.verified,
      connectorId: 'missing-connector',
    );

    expect(
      () => ChargingStation(
        id: 'unknown-availability-connector',
        countryCode: 'EC',
        sources: [ownedSource],
        availabilityObservations: [observation],
      ),
      throwsArgumentError,
    );
  });

  test('rejects unknown availability as an observation', () {
    expect(
      () => ChargingAvailabilityObservation(
        availability: ConnectorAvailability.unknown,
        observedAt: importedAt,
        sourceRecord: source(),
        verificationStatus: StationVerificationStatus.verified,
      ),
      throwsArgumentError,
    );
  });

  test('requires provenance and valid verified timestamps', () {
    expect(
      () => ChargingStation(id: 'x', countryCode: 'EC', sources: []),
      throwsArgumentError,
    );
    expect(
      () => source(status: StationVerificationStatus.verified),
      throwsArgumentError,
    );
    final verifiedSource = StationSourceRecord(
      sourceName: 'Fixture source',
      importedAt: importedAt,
      verificationStatus: StationVerificationStatus.verified,
      lastVerifiedAt: importedAt,
    );
    expect(verifiedSource.sourceName, 'Fixture source');
  });

  test('rejects invalid station identity and country codes', () {
    expect(
      () => ChargingStation(id: ' ', countryCode: 'EC', sources: [source()]),
      throwsArgumentError,
    );
    expect(
      () => ChargingStation(id: 's', countryCode: 'ECU', sources: [source()]),
      throwsArgumentError,
    );
  });

  test(
    'validates connector power and quantity without fabricating defaults',
    () {
      expect(
        () =>
            StationConnector(type: ConnectorType.type2, maxPowerKw: double.nan),
        throwsArgumentError,
      );
      expect(
        () => StationConnector(type: ConnectorType.type2, quantity: 0),
        throwsArgumentError,
      );
      expect(StationConnector(type: ConnectorType.type2).quantity, isNull);
    },
  );
}
