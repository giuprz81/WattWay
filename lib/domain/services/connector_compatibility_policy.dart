import '../entities/charging_station.dart';
import '../entities/charging_point.dart';
import '../entities/connector_type.dart';
import '../entities/connector_compatibility.dart';
import '../entities/station_connector.dart';
import '../entities/vehicle_profile.dart';

export '../entities/connector_compatibility.dart';

/// Compares connector facts only; it does not imply live availability.
class ConnectorCompatibilityPolicy {
  const ConnectorCompatibilityPolicy();

  ConnectorCompatibility evaluate({
    required VehicleProfile vehicle,
    required ChargingStation station,
  }) => evaluateWithEvidence(vehicle: vehicle, station: station).compatibility;

  /// Returns the existing compatibility decision and its positive evidence.
  ///
  /// Matching connector records describe reported connector types; they do not
  /// imply that a connector is operational or currently available.
  ConnectorCompatibilityEvaluation evaluateWithEvidence({
    required VehicleProfile vehicle,
    required ChargingStation station,
  }) {
    final vehicleTypes = vehicle.connectors
        .where((type) => type != ConnectorType.other)
        .toSet();
    final customConnectorType = vehicle.connectors.contains(ConnectorType.other)
        ? _normalize(vehicle.otherConnectorName)
        : null;
    final hasUnidentifiedOtherConnector =
        vehicle.connectors.contains(ConnectorType.other) &&
        customConnectorType == null;
    if (vehicleTypes.isEmpty && customConnectorType == null) {
      return ConnectorCompatibilityEvaluation(
        compatibility: ConnectorCompatibility.unknown,
      );
    }

    final stationConnectors = <StationConnector>[
      ...?station.connectorSummaries,
      for (final point in station.chargingPoints ?? <ChargingPoint>[])
        ...?point.connectors,
    ];

    final matchingConnectors = <StationConnector>[];
    for (final connector in stationConnectors) {
      if (connector.type != null &&
          connector.type != ConnectorType.other &&
          vehicleTypes.contains(connector.type)) {
        if (!matchingConnectors.contains(connector)) {
          matchingConnectors.add(connector);
        }
      }
      if (connector.type == ConnectorType.other &&
          customConnectorType != null &&
          _normalize(connector.sourceTypeLabel) == customConnectorType) {
        if (!matchingConnectors.contains(connector)) {
          matchingConnectors.add(connector);
        }
      }
    }
    if (matchingConnectors.isNotEmpty) {
      return ConnectorCompatibilityEvaluation(
        compatibility: ConnectorCompatibility.compatible,
        matchingConnectors: matchingConnectors,
      );
    }

    // An unnamed vehicle-specific connector may still match, so absence of a
    // known match cannot establish incompatibility.
    if (hasUnidentifiedOtherConnector) {
      return ConnectorCompatibilityEvaluation(
        compatibility: ConnectorCompatibility.unknown,
      );
    }

    final stationInventoryIsClassifiable =
        station.connectorInformationCompleteness ==
            ConnectorInformationCompleteness.complete &&
        stationConnectors.isNotEmpty &&
        stationConnectors.every(
          (connector) =>
              connector.type != null &&
              (connector.type != ConnectorType.other ||
                  _normalize(connector.sourceTypeLabel) != null),
        );
    return ConnectorCompatibilityEvaluation(
      compatibility: stationInventoryIsClassifiable
          ? ConnectorCompatibility.incompatible
          : ConnectorCompatibility.unknown,
    );
  }

  String? _normalize(String? value) {
    final normalized = value?.trim().toLowerCase();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }
}
