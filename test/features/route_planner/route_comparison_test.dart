import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/route_option.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/services/route_comparison.dart';
import 'package:wattway/domain/services/route_energy_estimator.dart';

void main() {
  const estimator = RouteEnergyEstimator();
  final vehicle = VehicleProfile(
    brand: 'Marca',
    model: 'Modelo',
    batteryCapacityKwh: 100,
    averageConsumptionKwhPer100Km: 15,
    connectors: const [ConnectorType.type2],
  );
  const request = RouteRequest(
    origin: RouteLocation('Origen'),
    destination: RouteLocation('Destino'),
    initialBatteryPercent: 100,
    minimumArrivalBatteryPercent: 0,
  );

  test('compara duración, consumo de WattWay y ruta equilibrada', () {
    final routes = [
      _evaluate(estimator, vehicle, request, 'A', 100, 60),
      _evaluate(estimator, vehicle, request, 'B', 200, 30),
      _evaluate(estimator, vehicle, request, 'C', 120, 40),
    ];

    final comparison = RouteComparison.evaluate(routes);

    expect(
      comparison.badgesFor(0),
      contains(RouteComparisonBadge.lowestConsumption),
    );
    expect(comparison.badgesFor(1), contains(RouteComparisonBadge.fastest));
    expect(comparison.badgesFor(2), contains(RouteComparisonBadge.balanced));
  });

  test('una sola ruta no recibe etiquetas comparativas', () {
    final route = _evaluate(estimator, vehicle, request, 'solo', 100, 60);
    final comparison = RouteComparison.evaluate([route]);

    expect(comparison.routes, hasLength(1));
    expect(comparison.badgesFor(0), isEmpty);
  });

  test(
    'identifica empate en duración sin elegir una ruta como única ganadora',
    () {
      final routes = [
        _evaluate(estimator, vehicle, request, 'A', 100, 45),
        _evaluate(estimator, vehicle, request, 'B', 120, 45),
      ];
      final comparison = RouteComparison.evaluate(routes);

      for (var index = 0; index < routes.length; index++) {
        expect(
          comparison.badgesFor(index),
          contains(RouteComparisonBadge.fastestTie),
        );
        expect(
          comparison.badgesFor(index),
          isNot(contains(RouteComparisonBadge.fastest)),
        );
      }
    },
  );

  test('identifica empate en energía estimada', () {
    final routes = [
      _evaluate(estimator, vehicle, request, 'A', 100, 60),
      _evaluate(estimator, vehicle, request, 'B', 100, 30),
    ];
    final comparison = RouteComparison.evaluate(routes);

    for (var index = 0; index < routes.length; index++) {
      expect(
        comparison.badgesFor(index),
        contains(RouteComparisonBadge.lowestConsumptionTie),
      );
      expect(
        comparison.badgesFor(index),
        isNot(contains(RouteComparisonBadge.lowestConsumption)),
      );
    }
  });

  test('identifica empate en la puntuación equilibrada', () {
    final routes = [
      _evaluate(estimator, vehicle, request, 'A', 200, 30),
      _evaluate(estimator, vehicle, request, 'B', 100, 90),
    ];
    final comparison = RouteComparison.evaluate(routes);

    for (var index = 0; index < routes.length; index++) {
      expect(
        comparison.badgesFor(index),
        contains(RouteComparisonBadge.balancedTie),
      );
      expect(
        comparison.badgesFor(index),
        isNot(contains(RouteComparisonBadge.balanced)),
      );
    }
  });

  test(
    'si duración y energía son iguales, declara empate en los tres criterios',
    () {
      final routes = [
        _evaluate(estimator, vehicle, request, 'A', 100, 60),
        _evaluate(estimator, vehicle, request, 'B', 100, 60),
      ];
      final comparison = RouteComparison.evaluate(routes);

      for (var index = 0; index < routes.length; index++) {
        expect(
          comparison.badgesFor(index),
          contains(RouteComparisonBadge.fastestTie),
        );
        expect(
          comparison.badgesFor(index),
          contains(RouteComparisonBadge.lowestConsumptionTie),
        );
        expect(
          comparison.badgesFor(index),
          contains(RouteComparisonBadge.balancedTie),
        );
      }
    },
  );
}

RouteEvaluation _evaluate(
  RouteEnergyEstimator estimator,
  VehicleProfile vehicle,
  RouteRequest request,
  String id,
  double distanceKm,
  int durationMinutes,
) {
  final route = RouteOption(
    id: id,
    distanceKm: distanceKm,
    duration: Duration(minutes: durationMinutes),
  );
  return RouteEvaluation(
    route: route,
    energy: estimator.estimate(
      route: route,
      request: request,
      vehicleProfile: vehicle,
    ),
  );
}
