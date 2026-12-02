enum VehicleConnector {
  type1('Tipo 1 (J1772)'),
  type2('Tipo 2 (Mennekes)'),
  ccs1('CCS1'),
  ccs2('CCS2'),
  chademo('CHAdeMO'),
  gbT('GB/T'),
  nacs('NACS (SAE J3400)'),
  other('Otro');

  const VehicleConnector(this.label);

  final String label;
}

class VehicleProfile {
  VehicleProfile({
    required this.brand,
    required this.model,
    required this.batteryCapacityKwh,
    required this.averageConsumptionKwhPer100Km,
    required List<VehicleConnector> connectors,
    this.year,
    this.maxAcChargingPowerKw,
    this.maxDcChargingPowerKw,
    this.otherConnectorName,
  }) : connectors = List<VehicleConnector>.unmodifiable(connectors);

  final String brand;
  final String model;
  final int? year;
  final double batteryCapacityKwh;
  final double averageConsumptionKwhPer100Km;
  final List<VehicleConnector> connectors;
  final double? maxAcChargingPowerKw;
  final double? maxDcChargingPowerKw;
  final String? otherConnectorName;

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

  factory VehicleProfile.fromJson(Map<String, dynamic> json) {
    final storedConnectors = json['connectors'];
    if (storedConnectors is! List<dynamic>) {
      throw const FormatException('La lista de conectores no es válida.');
    }

    return VehicleProfile(
      brand: json['brand'] as String,
      model: json['model'] as String,
      year: json['year'] as int?,
      batteryCapacityKwh: (json['batteryCapacityKwh'] as num).toDouble(),
      averageConsumptionKwhPer100Km:
          (json['averageConsumptionKwhPer100Km'] as num).toDouble(),
      connectors: storedConnectors
          .map((value) => VehicleConnector.values.byName(value as String))
          .toList(),
      maxAcChargingPowerKw: (json['maxAcChargingPowerKw'] as num?)?.toDouble(),
      maxDcChargingPowerKw: (json['maxDcChargingPowerKw'] as num?)?.toDouble(),
      otherConnectorName: json['otherConnectorName'] as String?,
    );
  }
}
