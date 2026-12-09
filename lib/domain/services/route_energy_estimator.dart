import '../entities/route_option.dart';
import '../entities/route_request.dart';
import '../entities/vehicle_profile.dart';

class RouteEnergyEstimator {
  const RouteEnergyEstimator();

  static const _absoluteToleranceKwh = 1e-9;
  static const _relativeTolerance = 1e-12;

  RouteEnergyEstimate estimate({
    required RouteOption route,
    required RouteRequest request,
    required VehicleProfile? vehicleProfile,
  }) {
    request.validate();

    final vehicle = vehicleProfile;
    if (vehicle == null) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.missingVehicleProfile,
      );
    }
    if (!route.distanceKm.isFinite || route.distanceKm < 0) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.invalidDistance,
      );
    }
    if (route.duration.isNegative) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.invalidDuration,
      );
    }

    final capacityKwh = vehicle.batteryCapacityKwh;
    final consumptionKwhPer100Km = vehicle.averageConsumptionKwhPer100Km;
    if (!capacityKwh.isFinite || capacityKwh <= 0) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.invalidBatteryCapacity,
      );
    }
    if (!consumptionKwhPer100Km.isFinite || consumptionKwhPer100Km <= 0) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.invalidConsumption,
      );
    }

    final initialBatteryKwh =
        capacityKwh * (request.initialBatteryPercent / 100);
    final reserveKwh =
        capacityKwh * (request.minimumArrivalBatteryPercent / 100);
    final energyRequiredKwh = route.distanceKm * (consumptionKwhPer100Km / 100);
    if (!initialBatteryKwh.isFinite ||
        !reserveKwh.isFinite ||
        !energyRequiredKwh.isFinite) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.nonFiniteEstimate,
      );
    }

    final rawRemainingBatteryKwh = initialBatteryKwh - energyRequiredKwh;
    if (!rawRemainingBatteryKwh.isFinite) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.nonFiniteRemainingBattery,
      );
    }

    final relativeToleranceKwh = capacityKwh * _relativeTolerance;
    final toleranceKwh = relativeToleranceKwh > _absoluteToleranceKwh
        ? relativeToleranceKwh
        : _absoluteToleranceKwh;
    final availableEnergyKwh = initialBatteryKwh - reserveKwh;
    final rawEnergyDeficitKwh = energyRequiredKwh - availableEnergyKwh;
    if (!availableEnergyKwh.isFinite || !rawEnergyDeficitKwh.isFinite) {
      throw const RouteEnergyCalculationException(
        RouteEnergyFailure.nonFiniteEstimate,
      );
    }

    final hasEnoughEnergyToReach = rawRemainingBatteryKwh >= -toleranceKwh;
    final meetsArrivalReserve =
        rawRemainingBatteryKwh >= reserveKwh - toleranceKwh;
    final remainingBatteryKwh = rawRemainingBatteryKwh.abs() <= toleranceKwh
        ? 0.0
        : rawRemainingBatteryKwh;
    final estimatedArrivalBatteryKwh = remainingBatteryKwh
        .clamp(0.0, capacityKwh)
        .toDouble();

    return RouteEnergyEstimate(
      energyRequiredKwh: energyRequiredKwh,
      initialBatteryKwh: initialBatteryKwh,
      reserveKwh: reserveKwh,
      remainingBatteryKwh: remainingBatteryKwh,
      estimatedArrivalBatteryKwh: estimatedArrivalBatteryKwh,
      estimatedArrivalBatteryPercent:
          estimatedArrivalBatteryKwh / capacityKwh * 100,
      energyDeficitKwh: rawEnergyDeficitKwh > toleranceKwh
          ? rawEnergyDeficitKwh
          : 0,
      hasEnoughEnergyToReach: hasEnoughEnergyToReach,
      meetsArrivalReserve: meetsArrivalReserve,
    );
  }
}

class RouteEnergyEstimate {
  const RouteEnergyEstimate({
    required this.energyRequiredKwh,
    required this.initialBatteryKwh,
    required this.reserveKwh,
    required this.remainingBatteryKwh,
    required this.estimatedArrivalBatteryKwh,
    required this.estimatedArrivalBatteryPercent,
    required this.energyDeficitKwh,
    required this.hasEnoughEnergyToReach,
    required this.meetsArrivalReserve,
  });

  final double energyRequiredKwh;
  final double initialBatteryKwh;
  final double reserveKwh;

  /// Can be negative when the estimated route use exceeds the starting charge.
  final double remainingBatteryKwh;

  /// Clamped to the physical range of the battery for display.
  final double estimatedArrivalBatteryKwh;
  final double estimatedArrivalBatteryPercent;

  /// Energy still needed to reach the destination while preserving the reserve.
  final double energyDeficitKwh;
  final bool hasEnoughEnergyToReach;
  final bool meetsArrivalReserve;

  bool get isViable => hasEnoughEnergyToReach && meetsArrivalReserve;
}

enum RouteEnergyFailure {
  missingVehicleProfile,
  invalidDistance,
  invalidDuration,
  invalidBatteryCapacity,
  invalidConsumption,
  nonFiniteEstimate,
  nonFiniteRemainingBattery,
}

class RouteEnergyCalculationException implements Exception {
  const RouteEnergyCalculationException(this.failure);

  final RouteEnergyFailure failure;

  @override
  String toString() => 'Route energy calculation failed: $failure';
}
