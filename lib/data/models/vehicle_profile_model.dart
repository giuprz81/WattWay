import '../../domain/entities/vehicle_profile.dart';
import '../../domain/entities/connector_type.dart';

class VehicleProfileModel {
  VehicleProfileModel({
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

  factory VehicleProfileModel.fromEntity(VehicleProfile profile) {
    return VehicleProfileModel(
      brand: profile.brand,
      model: profile.model,
      year: profile.year,
      batteryCapacityKwh: profile.batteryCapacityKwh,
      averageConsumptionKwhPer100Km: profile.averageConsumptionKwhPer100Km,
      connectors: profile.connectors,
      maxAcChargingPowerKw: profile.maxAcChargingPowerKw,
      maxDcChargingPowerKw: profile.maxDcChargingPowerKw,
      otherConnectorName: profile.otherConnectorName,
    );
  }

  factory VehicleProfileModel.fromJson(Map<String, dynamic> json) {
    final storedConnectors = json['connectors'];
    if (storedConnectors is! List<dynamic>) {
      throw const FormatException('La lista de conectores no es válida.');
    }

    return VehicleProfileModel(
      brand: json['brand'] as String,
      model: json['model'] as String,
      year: json['year'] as int?,
      batteryCapacityKwh: (json['batteryCapacityKwh'] as num).toDouble(),
      averageConsumptionKwhPer100Km:
          (json['averageConsumptionKwhPer100Km'] as num).toDouble(),
      connectors: storedConnectors
          .map((value) => ConnectorType.values.byName(value as String))
          .toList(),
      maxAcChargingPowerKw: (json['maxAcChargingPowerKw'] as num?)?.toDouble(),
      maxDcChargingPowerKw: (json['maxDcChargingPowerKw'] as num?)?.toDouble(),
      otherConnectorName: json['otherConnectorName'] as String?,
    );
  }

  VehicleProfile toEntity() => VehicleProfile(
    brand: brand,
    model: model,
    year: year,
    batteryCapacityKwh: batteryCapacityKwh,
    averageConsumptionKwhPer100Km: averageConsumptionKwhPer100Km,
    connectors: connectors,
    maxAcChargingPowerKw: maxAcChargingPowerKw,
    maxDcChargingPowerKw: maxDcChargingPowerKw,
    otherConnectorName: otherConnectorName,
  );

  Map<String, Object?> toJson() => {
    'brand': brand,
    'model': model,
    'year': year,
    'batteryCapacityKwh': batteryCapacityKwh,
    'averageConsumptionKwhPer100Km': averageConsumptionKwhPer100Km,
    'connectors': connectors.map((connector) => connector.name).toList(),
    'maxAcChargingPowerKw': maxAcChargingPowerKw,
    'maxDcChargingPowerKw': maxDcChargingPowerKw,
    'otherConnectorName': otherConnectorName,
  };
}
