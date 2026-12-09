import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/route_option.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/repositories/route_repository.dart';
import 'package:wattway/domain/services/route_comparison.dart';
import 'package:wattway/domain/usecases/plan_routes_use_case.dart';

void main() {
  test(
    'fetches routes, estimates energy and compares received options',
    () async {
      final repository = _FakeRouteRepository([
        const RouteOption(
          id: 'r1',
          distanceKm: 100,
          duration: Duration(hours: 2),
        ),
        const RouteOption(
          id: 'r2',
          distanceKm: 120,
          duration: Duration(hours: 1),
        ),
      ]);
      final useCase = PlanRoutesUseCase(repository);

      final result = await useCase(request: _request, vehicleProfile: _profile);

      expect(repository.lastRequest, same(_request));
      expect(result.routes, hasLength(2));
      expect(result.routes.first.energy.energyRequiredKwh, 15);
      expect(result.badgesFor(1), contains(RouteComparisonBadge.fastest));
    },
  );

  test('preserves an empty repository result', () async {
    final result = await PlanRoutesUseCase(_FakeRouteRepository([]))(
      request: _request,
      vehicleProfile: _profile,
    );

    expect(result.routes, isEmpty);
  });

  test('reports a missing vehicle with a semantic domain failure', () async {
    final useCase = PlanRoutesUseCase(_FakeRouteRepository(const []));

    expect(
      () => useCase(request: _request, vehicleProfile: null),
      throwsA(
        isA<PlanRoutesException>().having(
          (error) => error.failure,
          'failure',
          PlanRoutesFailure.missingVehicleProfile,
        ),
      ),
    );
  });
}

const _request = RouteRequest(
  origin: RouteLocation('Origen'),
  destination: RouteLocation('Destino'),
  initialBatteryPercent: 80,
  minimumArrivalBatteryPercent: 15,
);

final _profile = VehicleProfile(
  brand: 'Marca',
  model: 'Modelo',
  batteryCapacityKwh: 60,
  averageConsumptionKwhPer100Km: 15,
  connectors: const [ConnectorType.type2],
);

class _FakeRouteRepository implements RouteRepository {
  _FakeRouteRepository(this.routes);

  final List<RouteOption> routes;
  RouteRequest? lastRequest;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    lastRequest = request;
    return routes;
  }
}
