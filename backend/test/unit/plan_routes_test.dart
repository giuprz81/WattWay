import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  test(
    'delegates valid text endpoints and preserves returned routes',
    () async {
      final provider = _FakeRouteProvider([
        const RouteOption(
          id: 'route-1',
          distanceMeters: 12000,
          durationSeconds: 900,
        ),
      ]);
      final routes = await PlanRoutesUseCase(provider)(_request);

      expect(provider.lastRequest, same(_request));
      expect(routes.single.id, 'route-1');
      expect(routes.single.distanceMeters, 12000);
      expect(routes.single.durationSeconds, 900);
    },
  );

  test('preserves an empty provider result', () async {
    final routes = await PlanRoutesUseCase(_FakeRouteProvider([]))(_request);

    expect(routes, isEmpty);
  });

  test('rejects blank request locations before calling the provider', () async {
    final provider = _FakeRouteProvider([]);
    const request = RouteRequest(originQuery: ' ', destinationQuery: 'Cuenca');

    await expectLater(
      PlanRoutesUseCase(provider)(request),
      throwsA(
        isA<RouteFailureException>()
            .having(
              (error) => error.failure,
              'failure',
              RouteFailure.requestInvalid,
            )
            .having(
              (error) => error.endpoint,
              'endpoint',
              RouteEndpoint.origin,
            ),
      ),
    );
    expect(provider.calls, 0);
  });

  test('rejects invalid provider route data', () async {
    final useCase = PlanRoutesUseCase(
      _FakeRouteProvider([
        const RouteOption(id: '  ', distanceMeters: -1, durationSeconds: 2),
      ]),
    );

    await expectLater(
      useCase(_request),
      throwsA(
        isA<RouteFailureException>().having(
          (error) => error.failure,
          'failure',
          RouteFailure.routeServiceInvalidResponse,
        ),
      ),
    );
  });

  test('maps unexpected provider exceptions to an internal failure', () async {
    final diagnostics = <(Object, StackTrace)>[];
    final useCase = PlanRoutesUseCase(
      _FakeRouteProvider([], error: StateError('test')),
      onUnexpectedError: (error, stackTrace) {
        diagnostics.add((error, stackTrace));
      },
    );

    await expectLater(
      useCase(_request),
      throwsA(
        isA<RouteFailureException>().having(
          (error) => error.failure,
          'failure',
          RouteFailure.internalError,
        ),
      ),
    );
    expect(diagnostics, hasLength(1));
    expect(diagnostics.single.$1, isA<StateError>());
    expect(diagnostics.single.$2.toString(), isNotEmpty);
  });

  test('does not report or remap known provider failures', () async {
    var reported = false;
    final useCase = PlanRoutesUseCase(
      _FakeRouteProvider(
        [],
        error: const RouteFailureException(
          RouteFailure.routeServiceUnavailable,
        ),
      ),
      onUnexpectedError: (_, _) => reported = true,
    );

    await expectLater(
      useCase(_request),
      throwsA(
        isA<RouteFailureException>().having(
          (error) => error.failure,
          'failure',
          RouteFailure.routeServiceUnavailable,
        ),
      ),
    );
    expect(reported, isFalse);
  });
}

const _request = RouteRequest(
  originQuery: 'Quito, Ecuador',
  destinationQuery: 'Cuenca, Ecuador',
);

class _FakeRouteProvider implements RouteProvider {
  _FakeRouteProvider(this.routes, {this.error});

  final List<RouteOption> routes;
  final Object? error;
  RouteRequest? lastRequest;
  int calls = 0;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    calls++;
    lastRequest = request;
    if (error != null) throw error!;
    return routes;
  }
}
