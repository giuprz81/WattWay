import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/route_option.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/services/route_energy_estimator.dart';

void main() {
  const estimator = RouteEnergyEstimator();

  test('calcula consumo y batería estimada con carga suficiente', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 100),
      request: _request(initial: 80, reserve: 15),
      vehicleProfile: _vehicle(),
    );

    expect(estimate.energyRequiredKwh, 15);
    expect(estimate.initialBatteryKwh, 48);
    expect(estimate.estimatedArrivalBatteryKwh, 33);
    expect(estimate.estimatedArrivalBatteryPercent, closeTo(55, 0.0001));
    expect(estimate.hasEnoughEnergyToReach, isTrue);
    expect(estimate.meetsArrivalReserve, isTrue);
    expect(estimate.isViable, isTrue);
  });

  test('OMODA: deficit includes the 10 percent reserve', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 463.2),
      request: _request(initial: 100, reserve: 10),
      vehicleProfile: _vehicle(capacityKwh: 50.6, consumptionKwhPer100Km: 14.5),
    );

    expect(estimate.initialBatteryKwh, closeTo(50.6, 1e-10));
    expect(estimate.reserveKwh, closeTo(5.06, 1e-10));
    expect(
      estimate.initialBatteryKwh - estimate.reserveKwh,
      closeTo(45.54, 1e-10),
    );
    expect(estimate.energyRequiredKwh, closeTo(67.164, 1e-10));
    expect(estimate.energyDeficitKwh, closeTo(21.624, 1e-10));
    expect(estimate.remainingBatteryKwh, closeTo(-16.564, 1e-10));
    expect(estimate.estimatedArrivalBatteryKwh, 0);
    expect(estimate.estimatedArrivalBatteryPercent, 0);
    expect(estimate.hasEnoughEnergyToReach, isFalse);
    expect(estimate.meetsArrivalReserve, isFalse);
    expect(estimate.isViable, isFalse);
  });

  test('80 percent initial battery and 15 percent reserve', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 250),
      request: _request(initial: 80, reserve: 15),
      vehicleProfile: _vehicle(capacityKwh: 50.6, consumptionKwhPer100Km: 14.5),
    );

    expect(estimate.energyRequiredKwh, closeTo(36.25, 1e-10));
    expect(estimate.initialBatteryKwh, closeTo(40.48, 1e-10));
    expect(estimate.reserveKwh, closeTo(7.59, 1e-10));
    expect(estimate.energyDeficitKwh, closeTo(3.36, 1e-10));
    expect(estimate.estimatedArrivalBatteryPercent, closeTo(8.35968, 0.00001));
    expect(estimate.hasEnoughEnergyToReach, isTrue);
    expect(estimate.meetsArrivalReserve, isFalse);
    expect(estimate.isViable, isFalse);
  });

  test('route that preserves the reserve has zero deficit', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 200),
      request: _request(initial: 80, reserve: 15),
      vehicleProfile: _vehicle(capacityKwh: 50.6, consumptionKwhPer100Km: 14.5),
    );

    expect(estimate.energyRequiredKwh, closeTo(29, 1e-10));
    expect(estimate.energyDeficitKwh, 0);
    expect(estimate.estimatedArrivalBatteryPercent, closeTo(22.6877, 0.0001));
    expect(estimate.hasEnoughEnergyToReach, isTrue);
    expect(estimate.meetsArrivalReserve, isTrue);
    expect(estimate.isViable, isTrue);
  });

  test('route using exactly the available energy preserves the reserve', () {
    const capacityKwh = 50.6;
    const consumptionKwhPer100Km = 14.5;
    const reservePercent = 10;
    final availableEnergyKwh = capacityKwh * (1 - reservePercent / 100);
    final distanceKm = availableEnergyKwh / consumptionKwhPer100Km * 100;
    final estimate = estimator.estimate(
      route: _route(distanceKm: distanceKm),
      request: _request(initial: 100, reserve: reservePercent),
      vehicleProfile: _vehicle(
        capacityKwh: capacityKwh,
        consumptionKwhPer100Km: consumptionKwhPer100Km,
      ),
    );

    expect(estimate.energyRequiredKwh, closeTo(45.54, 1e-9));
    expect(estimate.energyDeficitKwh, 0);
    expect(estimate.estimatedArrivalBatteryPercent, closeTo(10, 1e-9));
    expect(estimate.meetsArrivalReserve, isTrue);
    expect(estimate.isViable, isTrue);
  });

  test('zero distance with zero initial battery and reserve is valid', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 0),
      request: _request(initial: 0, reserve: 0),
      vehicleProfile: _vehicle(),
    );

    expect(estimate.energyRequiredKwh, 0);
    expect(estimate.energyDeficitKwh, 0);
    expect(estimate.estimatedArrivalBatteryPercent, 0);
    expect(estimate.isViable, isTrue);
  });

  test('marca como insuficiente una ruta que excede la carga inicial', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 250),
      request: _request(initial: 50, reserve: 10),
      vehicleProfile: _vehicle(),
    );

    expect(estimate.energyRequiredKwh, 37.5);
    expect(estimate.hasEnoughEnergyToReach, isFalse);
    expect(estimate.energyDeficitKwh, 13.5);
    expect(estimate.estimatedArrivalBatteryPercent, 0);
    expect(estimate.isViable, isFalse);
  });

  test(
    'considera suficiente la energía cuando el saldo es exactamente cero',
    () {
      final estimate = estimator.estimate(
        route: _route(distanceKm: 200),
        request: _request(initial: 50, reserve: 0),
        vehicleProfile: _vehicle(),
      );

      expect(estimate.energyRequiredKwh, 30);
      expect(estimate.remainingBatteryKwh, 0);
      expect(estimate.hasEnoughEnergyToReach, isTrue);
      expect(estimate.meetsArrivalReserve, isTrue);
      expect(estimate.isViable, isTrue);
    },
  );

  test(
    'considera suficiente la energía cuando llega exactamente a la reserva',
    () {
      final estimate = estimator.estimate(
        route: _route(distanceKm: 260),
        request: _request(initial: 80, reserve: 15),
        vehicleProfile: _vehicle(),
      );

      expect(estimate.energyRequiredKwh, 39);
      expect(estimate.remainingBatteryKwh, 9);
      expect(estimate.meetsArrivalReserve, isTrue);
      expect(estimate.estimatedArrivalBatteryPercent, 15);
      expect(estimate.isViable, isTrue);
    },
  );

  test('tolera solo una diferencia de coma flotante diminuta', () {
    final atRoundingNoise = estimator.estimate(
      route: _route(distanceKm: 200.000000003),
      request: _request(initial: 50, reserve: 0),
      vehicleProfile: _vehicle(),
    );
    final realDeficit = estimator.estimate(
      route: _route(distanceKm: 200.0000004),
      request: _request(initial: 50, reserve: 0),
      vehicleProfile: _vehicle(),
    );

    expect(atRoundingNoise.hasEnoughEnergyToReach, isTrue);
    expect(atRoundingNoise.energyDeficitKwh, 0);
    expect(realDeficit.hasEnoughEnergyToReach, isFalse);
    expect(realDeficit.energyDeficitKwh, greaterThan(1e-9));
  });

  test('rechaza una ruta que alcanza el destino bajo la reserva elegida', () {
    final estimate = estimator.estimate(
      route: _route(distanceKm: 150),
      request: _request(initial: 50, reserve: 20),
      vehicleProfile: _vehicle(),
    );

    expect(estimate.hasEnoughEnergyToReach, isTrue);
    expect(estimate.estimatedArrivalBatteryPercent, 12.5);
    expect(estimate.energyDeficitKwh, 4.5);
    expect(estimate.meetsArrivalReserve, isFalse);
    expect(estimate.isViable, isFalse);
  });

  test('rechaza distancia inválida y perfil faltante', () {
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: -1),
        request: _request(),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteEnergyCalculationException>()),
    );
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 10),
        request: _request(),
        vehicleProfile: null,
      ),
      throwsA(isA<RouteEnergyCalculationException>()),
    );
    expect(
      () => estimator.estimate(
        route: RouteOption(
          id: 'negative-duration',
          distanceKm: 10,
          duration: const Duration(microseconds: -1),
        ),
        request: _request(),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteEnergyCalculationException>()),
    );
    for (final invalidDistance in [double.nan, double.infinity]) {
      expect(
        () => estimator.estimate(
          route: _route(distanceKm: invalidDistance),
          request: _request(),
          vehicleProfile: _vehicle(),
        ),
        throwsA(isA<RouteEnergyCalculationException>()),
      );
    }
  });

  test('rechaza capacidad y consumo inválidos, NaN e infinitos', () {
    for (final invalidCapacity in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        () => estimator.estimate(
          route: _route(distanceKm: 10),
          request: _request(),
          vehicleProfile: _vehicle(capacityKwh: invalidCapacity),
        ),
        throwsA(isA<RouteEnergyCalculationException>()),
      );
    }
    for (final invalidConsumption in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        () => estimator.estimate(
          route: _route(distanceKm: 10),
          request: _request(),
          vehicleProfile: _vehicle(consumptionKwhPer100Km: invalidConsumption),
        ),
        throwsA(isA<RouteEnergyCalculationException>()),
      );
    }
  });

  test('rechaza un resultado de consumo no finito por desbordamiento', () {
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: double.maxFinite),
        request: _request(initial: 100, reserve: 0),
        vehicleProfile: _vehicle(
          capacityKwh: 100,
          consumptionKwhPer100Km: double.maxFinite,
        ),
      ),
      throwsA(isA<RouteEnergyCalculationException>()),
    );
  });

  test('rechaza un deficit no finito por desbordamiento', () {
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 100),
        request: _request(initial: 0, reserve: 100),
        vehicleProfile: _vehicle(
          capacityKwh: double.maxFinite,
          consumptionKwhPer100Km: double.maxFinite,
        ),
      ),
      throwsA(isA<RouteEnergyCalculationException>()),
    );
  });

  test('rechaza porcentajes de solicitud fuera de rango y datos faltantes', () {
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 10),
        request: _request(initial: 101),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteRequestValidationException>()),
    );
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 10),
        request: _request(initial: -1),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteRequestValidationException>()),
    );
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 10),
        request: _request(reserve: 101),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteRequestValidationException>()),
    );
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 10),
        request: _request(reserve: -1),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteRequestValidationException>()),
    );
    expect(
      () => estimator.estimate(
        route: _route(distanceKm: 10),
        request: const RouteRequest(
          origin: RouteLocation(' '),
          destination: RouteLocation('Destino'),
          initialBatteryPercent: 80,
          minimumArrivalBatteryPercent: 15,
        ),
        vehicleProfile: _vehicle(),
      ),
      throwsA(isA<RouteRequestValidationException>()),
    );
  });
}

RouteOption _route({required double distanceKm}) => RouteOption(
  id: 'route',
  distanceKm: distanceKm,
  duration: const Duration(minutes: 60),
);

RouteRequest _request({int initial = 80, int reserve = 15}) => RouteRequest(
  origin: const RouteLocation('Origen'),
  destination: const RouteLocation('Destino'),
  initialBatteryPercent: initial,
  minimumArrivalBatteryPercent: reserve,
);

VehicleProfile _vehicle({
  double capacityKwh = 60,
  double consumptionKwhPer100Km = 15,
}) => VehicleProfile(
  brand: 'Marca',
  model: 'Modelo',
  batteryCapacityKwh: capacityKwh,
  averageConsumptionKwhPer100Km: consumptionKwhPer100Km,
  connectors: const [ConnectorType.type2],
);
