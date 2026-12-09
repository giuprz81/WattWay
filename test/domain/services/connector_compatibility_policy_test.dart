import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_point.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/services/connector_compatibility_policy.dart';

void main() {
  const policy = ConnectorCompatibilityPolicy();
  final vehicle = _vehicle(const [ConnectorType.type2]);

  test('reports compatible when a known connector matches', () {
    expect(
      policy.evaluate(
        vehicle: vehicle,
        station: _station(
          summaries: [StationConnector(type: ConnectorType.type2)],
        ),
      ),
      ConnectorCompatibility.compatible,
    );
  });

  test('reports incompatible only for a complete classifiable inventory', () {
    expect(
      policy.evaluate(
        vehicle: vehicle,
        station: _station(
          summaries: [StationConnector(type: ConnectorType.ccs2)],
          completeness: ConnectorInformationCompleteness.complete,
        ),
      ),
      ConnectorCompatibility.incompatible,
    );
  });

  test('keeps stations without connector information unknown', () {
    final noSummariesOrPoints = _station(
      completeness: ConnectorInformationCompleteness.complete,
    );
    final pointWithoutConnectorReport = _station(
      points: [ChargingPoint(id: 'point-without-connectors')],
      completeness: ConnectorInformationCompleteness.complete,
    );
    final pointWithNullConnectors = _station(
      points: [ChargingPoint(id: 'point-null-connectors', connectors: null)],
      completeness: ConnectorInformationCompleteness.complete,
    );

    expect(
      policy.evaluate(vehicle: vehicle, station: noSummariesOrPoints),
      ConnectorCompatibility.unknown,
    );
    expect(
      policy.evaluate(vehicle: vehicle, station: pointWithoutConnectorReport),
      ConnectorCompatibility.unknown,
    );
    expect(
      policy.evaluate(vehicle: vehicle, station: pointWithNullConnectors),
      ConnectorCompatibility.unknown,
    );
  });

  test(
    'does not infer incompatibility from partial or unknown connector data',
    () {
      final partial = _station(
        summaries: [StationConnector(type: ConnectorType.ccs2)],
        completeness: ConnectorInformationCompleteness.partial,
      );
      final unmapped = _station(
        summaries: [
          StationConnector(sourceTypeLabel: 'Unmapped fixture label'),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );

      expect(
        policy.evaluate(vehicle: vehicle, station: partial),
        ConnectorCompatibility.unknown,
      );
      expect(
        policy.evaluate(vehicle: vehicle, station: unmapped),
        ConnectorCompatibility.unknown,
      );
    },
  );

  test('reads known connectors from reported physical points', () {
    final station = _station(
      points: [
        ChargingPoint(
          id: 'point-fixture',
          connectors: [StationConnector(type: ConnectorType.type2)],
        ),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );

    expect(
      policy.evaluate(vehicle: vehicle, station: station),
      ConnectorCompatibility.compatible,
    );
  });

  test('known match wins even when other connector records are unknown', () {
    final station = _station(
      summaries: [
        StationConnector(sourceTypeLabel: 'Unmapped fixture connector'),
        StationConnector(type: ConnectorType.type2),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );

    expect(
      policy.evaluate(vehicle: vehicle, station: station),
      ConnectorCompatibility.compatible,
    );
  });

  test('matches custom Other labels only by normalized exact text', () {
    final customVehicle = _vehicle(const [
      ConnectorType.other,
    ], otherConnectorName: ' Custom Fixture Plug ');

    expect(
      policy.evaluate(
        vehicle: customVehicle,
        station: _station(
          summaries: [
            StationConnector(
              type: ConnectorType.other,
              sourceTypeLabel: 'custom fixture plug',
            ),
          ],
          completeness: ConnectorInformationCompleteness.complete,
        ),
      ),
      ConnectorCompatibility.compatible,
    );
    expect(
      policy.evaluate(
        vehicle: customVehicle,
        station: _station(
          summaries: [
            StationConnector(
              type: ConnectorType.other,
              sourceTypeLabel: 'different fixture plug',
            ),
          ],
          completeness: ConnectorInformationCompleteness.complete,
        ),
      ),
      ConnectorCompatibility.incompatible,
    );
  });

  test('reports unknown when the vehicle custom connector is unspecified', () {
    expect(
      policy.evaluate(
        vehicle: _vehicle(const [ConnectorType.other]),
        station: _station(
          summaries: [StationConnector(type: ConnectorType.type2)],
          completeness: ConnectorInformationCompleteness.complete,
        ),
      ),
      ConnectorCompatibility.unknown,
    );

    expect(
      policy.evaluate(
        vehicle: _vehicle(const [ConnectorType.type2, ConnectorType.other]),
        station: _station(
          summaries: [StationConnector(type: ConnectorType.ccs2)],
          completeness: ConnectorInformationCompleteness.complete,
        ),
      ),
      ConnectorCompatibility.unknown,
    );
  });
}

VehicleProfile _vehicle(
  List<ConnectorType> connectors, {
  String? otherConnectorName,
}) => VehicleProfile(
  brand: 'Fixture',
  model: 'Fixture',
  batteryCapacityKwh: 40,
  averageConsumptionKwhPer100Km: 15,
  connectors: connectors,
  otherConnectorName: otherConnectorName,
);

ChargingStation _station({
  List<StationConnector>? summaries,
  List<ChargingPoint>? points,
  ConnectorInformationCompleteness completeness =
      ConnectorInformationCompleteness.unknown,
}) => ChargingStation(
  id: 'station-fixture',
  countryCode: 'EC',
  sources: [
    StationSourceRecord(
      sourceName: 'Fixture source',
      importedAt: DateTime.utc(2026),
    ),
  ],
  connectorSummaries: summaries,
  chargingPoints: points,
  connectorInformationCompleteness: completeness,
);
