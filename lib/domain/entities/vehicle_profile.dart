import 'connector_type.dart';

class VehicleProfile {
  VehicleProfile({
    required this.brand,
    required this.model,
    required this.batteryCapacityKwh,
    required this.averageConsumptionKwhPer100Km,
    required List<ConnectorType> connectors,
    this.year,
    this.maxAcChargingPowerKw,
    this.maxDcChargingPowerKw,
    this.otherConnectorName,
  }) : connectors = List<ConnectorType>.unmodifiable(connectors);

  final String brand;
  final String model;
  final int? year;
  final double batteryCapacityKwh;
  final double averageConsumptionKwhPer100Km;
  final List<ConnectorType> connectors;
  final double? maxAcChargingPowerKw;
  final double? maxDcChargingPowerKw;
  final String? otherConnectorName;
}
