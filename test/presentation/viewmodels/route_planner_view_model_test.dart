import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/route_option.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/repositories/route_repository.dart';
import 'package:wattway/domain/repositories/vehicle_profile_repository.dart';
import 'package:wattway/domain/usecases/load_vehicle_profile_use_case.dart';
import 'package:wattway/domain/usecases/plan_routes_use_case.dart';
import 'package:wattway/presentation/viewmodels/route_planner_view_model.dart';

void main() {
  test('loads a saved profile', () async {
    final viewModel = _viewModel(profile: _profile);

    await viewModel.loadProfile();

    expect(viewModel.status, RoutePlannerStatus.ready);
    expect(viewModel.vehicleProfile, same(_profile));
  });

  test('reports an absent profile', () async {
    final viewModel = _viewModel();

    await viewModel.loadProfile();

    expect(viewModel.status, RoutePlannerStatus.profileMissing);
    expect(viewModel.vehicleProfile, isNull);
  });

  test('reports a profile loading failure', () async {
    final viewModel = _viewModel(loadError: StateError('storage'));

    await viewModel.loadProfile();

    expect(viewModel.status, RoutePlannerStatus.profileError);
    expect(viewModel.failure, RoutePlannerFailure.profileLoad);
  });

  test('ignores a profile load that completes after disposal', () async {
    final repository = _DeferredVehicleProfileRepository();
    final viewModel = RoutePlannerViewModel(
      LoadVehicleProfileUseCase(repository),
      PlanRoutesUseCase(_FakeRouteRepository([])),
    );
    var notifications = 0;
    var disposed = false;
    var notificationsAfterDispose = 0;
    viewModel.addListener(() {
      notifications++;
      if (disposed) notificationsAfterDispose++;
    });

    final loading = viewModel.loadProfile();
    expect(viewModel.status, RoutePlannerStatus.loadingProfile);
    expect(notifications, 1);

    disposed = true;
    viewModel.dispose();
    repository.completion.complete(_profile);
    await loading;

    expect(viewModel.status, RoutePlannerStatus.loadingProfile);
    expect(viewModel.vehicleProfile, isNull);
    expect(notifications, 1);
    expect(notificationsAfterDispose, 0);
  });

  test('exposes successful route results and the request snapshot', () async {
    final viewModel = _viewModel(
      profile: _profile,
      routeRepository: _FakeRouteRepository([
        const RouteOption(
          id: 'route',
          distanceKm: 100,
          duration: Duration(hours: 2),
        ),
      ]),
    );
    await viewModel.loadProfile();

    await viewModel.findRoutes(_request('Quito'));

    expect(viewModel.status, RoutePlannerStatus.success);
    expect(viewModel.displayedRequest?.origin.query, 'Quito');
    expect(viewModel.comparison?.routes.single.route.id, 'route');
  });

  test('reports an empty route response', () async {
    final viewModel = _viewModel(
      profile: _profile,
      routeRepository: _FakeRouteRepository([]),
    );
    await viewModel.loadProfile();

    await viewModel.findRoutes(_request('Quito'));

    expect(viewModel.status, RoutePlannerStatus.empty);
    expect(viewModel.comparison?.routes, isEmpty);
  });

  test('maps repository errors to a route error state', () async {
    final viewModel = _viewModel(
      profile: _profile,
      routeRepository: _FakeRouteRepository([], error: StateError('service')),
    );
    await viewModel.loadProfile();

    await viewModel.findRoutes(_request('Quito'));

    expect(viewModel.status, RoutePlannerStatus.routeError);
    expect(viewModel.failure, RoutePlannerFailure.routeService);
  });

  test(
    'maps semantic repository failures and preserves their endpoint',
    () async {
      const cases = <(RouteRepositoryFailure, RoutePlannerFailure)>[
        (
          RouteRepositoryFailure.invalidRequest,
          RoutePlannerFailure.invalidRequest,
        ),
        (
          RouteRepositoryFailure.locationNotFound,
          RoutePlannerFailure.locationNotFound,
        ),
        (
          RouteRepositoryFailure.locationAmbiguous,
          RoutePlannerFailure.locationAmbiguous,
        ),
        (
          RouteRepositoryFailure.locationNotDrivable,
          RoutePlannerFailure.locationNotDrivable,
        ),
        (RouteRepositoryFailure.rateLimited, RoutePlannerFailure.rateLimited),
        (RouteRepositoryFailure.timeout, RoutePlannerFailure.routeTimeout),
        (
          RouteRepositoryFailure.invalidResponse,
          RoutePlannerFailure.invalidRouteResponse,
        ),
        (
          RouteRepositoryFailure.unavailable,
          RoutePlannerFailure.routeUnavailable,
        ),
        (RouteRepositoryFailure.unexpected, RoutePlannerFailure.routeService),
      ];

      for (final (repositoryFailure, plannerFailure) in cases) {
        final viewModel = _viewModel(
          profile: _profile,
          routeRepository: _FakeRouteRepository(
            [],
            error: RouteRepositoryException(
              repositoryFailure,
              endpoint: RouteRequestEndpoint.destination,
            ),
          ),
        );
        await viewModel.loadProfile();
        await viewModel.findRoutes(_request('Quito'));

        expect(viewModel.failure, plannerFailure);
        expect(viewModel.failureEndpoint, RouteRequestEndpoint.destination);
        viewModel.dispose();
      }
    },
  );

  test('does not plan without a vehicle profile', () async {
    final routes = _FakeRouteRepository([]);
    final viewModel = _viewModel(routeRepository: routes);
    await viewModel.loadProfile();

    await viewModel.findRoutes(_request('Quito'));

    expect(viewModel.failure, RoutePlannerFailure.missingVehicleProfile);
    expect(routes.calls, 0);
  });

  test('ignores a route search that completes after disposal', () async {
    final routes = _DeferredRouteRepository();
    final viewModel = _viewModel(profile: _profile, routeRepository: routes);
    await viewModel.loadProfile();
    var notifications = 0;
    var disposed = false;
    var notificationsAfterDispose = 0;
    viewModel.addListener(() {
      notifications++;
      if (disposed) notificationsAfterDispose++;
    });

    final searching = viewModel.findRoutes(_request('Quito'));
    expect(viewModel.status, RoutePlannerStatus.loadingRoutes);
    expect(notifications, 1);

    disposed = true;
    viewModel.dispose();
    routes.calls.single.complete([
      const RouteOption(
        id: 'late-route',
        distanceKm: 100,
        duration: Duration(hours: 2),
      ),
    ]);
    await searching;

    expect(viewModel.status, RoutePlannerStatus.loadingRoutes);
    expect(viewModel.comparison, isNull);
    expect(viewModel.displayedRequest, isNull);
    expect(notifications, 1);
    expect(notificationsAfterDispose, 0);
  });

  test('an older response cannot replace a newer request result', () async {
    final routes = _DeferredRouteRepository();
    final viewModel = _viewModel(profile: _profile, routeRepository: routes);
    await viewModel.loadProfile();

    final oldQuery = viewModel.findRoutes(_request('Quito'));
    viewModel.invalidateRequest();
    final newQuery = viewModel.findRoutes(_request('Loja'));
    routes.calls[1].complete([
      const RouteOption(
        id: 'new',
        distanceKm: 200,
        duration: Duration(hours: 3),
      ),
    ]);
    await newQuery;
    routes.calls[0].complete([
      const RouteOption(
        id: 'old',
        distanceKm: 50,
        duration: Duration(hours: 1),
      ),
    ]);
    await oldQuery;

    expect(viewModel.displayedRequest?.origin.query, 'Loja');
    expect(viewModel.comparison?.routes.single.route.id, 'new');
  });
}

RoutePlannerViewModel _viewModel({
  VehicleProfile? profile,
  Object? loadError,
  RouteRepository? routeRepository,
}) => RoutePlannerViewModel(
  LoadVehicleProfileUseCase(_FakeVehicleProfileRepository(profile, loadError)),
  PlanRoutesUseCase(routeRepository ?? _FakeRouteRepository([])),
);

RouteRequest _request(String origin) => RouteRequest(
  origin: RouteLocation(origin),
  destination: const RouteLocation('Destino'),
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

class _FakeVehicleProfileRepository implements VehicleProfileRepository {
  _FakeVehicleProfileRepository(this.profile, this.error);

  final VehicleProfile? profile;
  final Object? error;

  @override
  Future<VehicleProfile?> load() async {
    if (error != null) throw error!;
    return profile;
  }

  @override
  Future<void> save(VehicleProfile profile) async {}
}

class _DeferredVehicleProfileRepository implements VehicleProfileRepository {
  final completion = Completer<VehicleProfile?>();

  @override
  Future<VehicleProfile?> load() => completion.future;

  @override
  Future<void> save(VehicleProfile profile) async {}
}

class _FakeRouteRepository implements RouteRepository {
  _FakeRouteRepository(this.routes, {this.error});

  final List<RouteOption> routes;
  final Object? error;
  int calls = 0;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    calls++;
    if (error != null) throw error!;
    return routes;
  }
}

class _DeferredRouteRepository implements RouteRepository {
  final calls = <Completer<List<RouteOption>>>[];

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) {
    final call = Completer<List<RouteOption>>();
    calls.add(call);
    return call.future;
  }
}
