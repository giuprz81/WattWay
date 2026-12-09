import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/models/charging_station_catalog_model.dart';

import '../support/charging_station_geojson_fixtures.dart';

void main() {
  test('parses an empty FeatureCollection and version metadata', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog(const [], catalogVersion: 'fixture-v2'),
    );

    expect(catalog.schemaVersion, '1.0.0');
    expect(catalog.catalogVersion, 'fixture-v2');
    expect(catalog.features, isEmpty);
  });

  test('parses feature identity, GeoJSON point and source properties', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([chargingStationFeature(id: 'fixture-quito')]),
    );
    final station = catalog.features.single;

    expect(station.id, 'fixture-quito');
    expect(station.longitude, -78.5);
    expect(station.latitude, -0.2);
    expect(station.countryCode, 'EC');
    expect(station.publicAccessConfirmed, isTrue);
    expect(station.establishmentType, isNull);
    expect(station.accessType, 'public');
    expect(station.accessTypeWasExplicit, isFalse);
    expect(station.infrastructureVerificationStatus, 'pending');
    expect(station.infrastructureVerificationAt, isNull);
    expect(station.sources.single.sourceName, 'Fixture source');
  });

  test('reads and serializes the expanded fields with stable wire names', () {
    final verifiedAt = '2026-02-03T12:00:00.000Z';
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'expanded-fixture',
          publicAccessConfirmed: false,
          establishmentType: 'shoppingMall',
          includeEstablishmentType: true,
          accessType: 'customersOnly',
          includeAccessType: true,
          infrastructureVerificationStatus: 'confirmed',
          includeInfrastructureVerificationStatus: true,
          infrastructureVerificationAt: verifiedAt,
          includeInfrastructureVerificationAt: true,
        ),
      ]),
    );
    final serialized = catalog.encode();
    final encodedProperties =
        ((jsonDecode(serialized) as Map<String, dynamic>)['features'] as List)
                .single['properties']
            as Map<String, dynamic>;

    expect(encodedProperties['establishmentType'], 'shoppingMall');
    expect(encodedProperties['accessType'], 'customersOnly');
    expect(encodedProperties['infrastructureVerificationStatus'], 'confirmed');
    expect(encodedProperties['infrastructureVerificationAt'], verifiedAt);
    final reparsed = ChargingStationCatalogModel.decode(serialized);
    expect(reparsed.features.single.accessType, 'customersOnly');
    expect(reparsed.features.single.accessTypeWasExplicit, isTrue);
  });

  test('round-trips stable source and connector evidence references', () {
    final catalog = ChargingStationCatalogModel.decode(
      chargingStationCatalog([
        chargingStationFeature(
          id: 'provenance-round-trip',
          sources: [
            {
              'id': 'operator-source',
              'sourceName': 'Fixture operator',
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
              'attribute': 'coordinates',
              'sourceId': 'operator-source',
              'verificationStatus': 'verified',
              'verifiedAt': '2026-08-10T12:15:00Z',
              'coordinateValue': [-78.5, -0.2],
            },
            {
              'attribute': 'connectorPower',
              'sourceId': 'operator-source',
              'connectorId': 'connector-one',
              'verificationStatus': 'verified',
              'verifiedAt': '2026-08-10T12:00:00Z',
            },
          ],
          availabilityObservations: [
            {
              'availability': 'occupied',
              'sourceId': 'operator-source',
              'connectorId': 'connector-one',
              'observedAt': '2026-08-10T12:30:00Z',
              'verificationStatus': 'verified',
            },
          ],
        ),
      ]),
    );

    final reparsed = ChargingStationCatalogModel.decode(catalog.encode());
    final station = reparsed.features.single;
    expect(station.sources.single.id, 'operator-source');
    expect(
      station.chargingPoints!.single.connectors!.single.id,
      'connector-one',
    );
    final coordinateEvidence = station.attributeEvidence.singleWhere(
      (evidence) => evidence.attribute == 'coordinates',
    );
    final connectorEvidence = station.attributeEvidence.singleWhere(
      (evidence) => evidence.attribute == 'connectorPower',
    );
    expect(coordinateEvidence.sourceId, 'operator-source');
    expect(coordinateEvidence.verifiedAt, DateTime.utc(2026, 8, 10, 12, 15));
    expect(coordinateEvidence.coordinateValue?.longitude, -78.5);
    expect(coordinateEvidence.coordinateValue?.latitude, -0.2);
    expect(connectorEvidence.sourceId, 'operator-source');
    expect(connectorEvidence.connectorId, 'connector-one');
    expect(station.availabilityObservations.single.sourceId, 'operator-source');
    expect(
      station.availabilityObservations.single.connectorId,
      'connector-one',
    );
  });

  test(
    'rejects explicit null accessType instead of falling back to legacy',
    () {
      expect(
        () => ChargingStationCatalogModel.decode(
          chargingStationCatalog([
            chargingStationFeature(
              id: 'null-access-fixture',
              accessType: null,
              includeAccessType: true,
            ),
          ]),
        ),
        throwsFormatException,
      );
    },
  );

  test('rejects malformed JSON, unsupported schema and duplicate IDs', () {
    expect(
      () => ChargingStationCatalogModel.decode('{ malformed'),
      throwsFormatException,
    );
    expect(
      () => ChargingStationCatalogModel.fromJson({
        'type': 'FeatureCollection',
        'schemaVersion': '99.0.0',
        'catalogVersion': 'fixture',
        'features': [],
      }),
      throwsFormatException,
    );
    final duplicate = chargingStationFeature();
    expect(
      () => ChargingStationCatalogModel.fromJson({
        'type': 'FeatureCollection',
        'schemaVersion': '1.0.0',
        'catalogVersion': 'fixture',
        'features': [duplicate, duplicate],
      }),
      throwsFormatException,
    );
  });

  test('rejects malformed feature geometry and missing provenance', () {
    final badGeometry = chargingStationFeature(extraProperties: {'sources': []})
      ..['geometry'] = {'type': 'LineString', 'coordinates': []};
    expect(
      () => ChargingStationCatalogModel.fromJson({
        'type': 'FeatureCollection',
        'schemaVersion': '1.0.0',
        'catalogVersion': 'fixture',
        'features': [badGeometry],
      }),
      throwsFormatException,
    );

    final missingSources = chargingStationFeature()
      ..['properties'] = {'countryCode': 'EC', 'publicAccessConfirmed': true};
    expect(
      () => ChargingStationCatalogModel.fromJson({
        'type': 'FeatureCollection',
        'schemaVersion': '1.0.0',
        'catalogVersion': 'fixture',
        'features': [missingSources],
      }),
      throwsFormatException,
    );
  });
}
