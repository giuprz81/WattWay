import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  test(
    'default app reports unavailable until a route provider is configured',
    () async {
      final app = createApp(config: const BackendConfig());
      final response = await app(
        _post({
          'origin': {'query': 'Quito'},
          'destination': {'query': 'Cuenca'},
        }),
      );
      final body =
          jsonDecode(await response.readAsString()) as Map<String, dynamic>;

      expect(response.statusCode, 503);
      expect(body['error']['code'], 'ROUTE_SERVICE_UNAVAILABLE');
      expect(
        body['error']['message'],
        isNot(contains('GOOGLE_ROUTES_API_KEY')),
      );
    },
  );

  test('GET /health succeeds without a Google key or provider call', () async {
    final provider = _FakeRouteProvider([]);
    final app = createApp(
      config: const BackendConfig(),
      routeProvider: provider,
    );

    final response = await app(
      Request('GET', Uri.parse('http://localhost$healthPath')),
    );

    expect(response.statusCode, 200);
    expect(jsonDecode(await response.readAsString()), {'status': 'ok'});
    expect(provider.called, isFalse);
  });

  test('health endpoint rejects methods other than GET', () async {
    final app = createApp(config: const BackendConfig());

    final response = await app(
      Request('POST', Uri.parse('http://localhost$healthPath')),
    );

    expect(response.statusCode, 405);
    expect(response.headers['allow'], 'GET');
  });

  group('POST /api/v1/routes', () {
    test(
      'returns the approved response shape and only provider routes',
      () async {
        final provider = _FakeRouteProvider([
          const RouteOption(
            id: 'route-1',
            distanceMeters: 100000,
            durationSeconds: 7200,
          ),
        ]);
        final handler = _handler(provider);

        final response = await handler(
          _post({
            'origin': {'query': 'Quito, Ecuador'},
            'destination': {'query': 'Cuenca, Ecuador'},
          }),
        );
        final body =
            jsonDecode(await response.readAsString()) as Map<String, dynamic>;

        expect(response.statusCode, 200);
        expect(body.keys.toSet(), {'requestId', 'routes'});
        expect((body['requestId'] as String), 'req_test');
        expect(body['routes'], [
          {'id': 'route-1', 'distanceMeters': 100000, 'durationSeconds': 7200},
        ]);
        expect(provider.lastRequest?.originQuery, 'Quito, Ecuador');
        expect(provider.lastRequest?.destinationQuery, 'Cuenca, Ecuador');
      },
    );

    test('returns an empty list when the provider finds no routes', () async {
      final response = await _handler(_FakeRouteProvider([]))(
        _post({
          'origin': {'query': 'Quito'},
          'destination': {'query': 'Cuenca'},
        }),
      );
      final body =
          jsonDecode(await response.readAsString()) as Map<String, dynamic>;

      expect(response.statusCode, 200);
      expect(body['routes'], isEmpty);
    });

    test(
      'validates missing, blank, mistyped and extra request fields',
      () async {
        final handler = _handler(_FakeRouteProvider([]));
        final invalidRequests = <Object?>[
          {
            'origin': {'query': 'Quito'},
          },
          {
            'origin': {'query': ' '},
            'destination': {'query': 'Cuenca'},
          },
          {
            'origin': {'query': 4},
            'destination': {'query': 'Cuenca'},
          },
          {
            'origin': {'query': 'Quito'},
            'destination': {'query': 'Cuenca'},
            'initialBatteryPercent': 80,
          },
        ];

        for (final request in invalidRequests) {
          final response = await handler(_post(request));
          final body =
              jsonDecode(await response.readAsString()) as Map<String, dynamic>;
          final error = body['error'] as Map<String, dynamic>;
          expect(response.statusCode, 400);
          expect(error['code'], 'REQUEST_INVALID');
          expect(body['requestId'], 'req_test');
        }
      },
    );

    test('rejects route request bodies larger than 16 KiB', () async {
      final provider = _FakeRouteProvider([]);
      final oversizedQuery = List.filled(maxRouteRequestBodyBytes, 'x').join();
      final response = await _handler(provider)(
        _post({
          'origin': {'query': oversizedQuery},
          'destination': {'query': 'Cuenca'},
        }),
      );
      final body = jsonDecode(await response.readAsString()) as Map;

      expect(response.statusCode, 400);
      expect(body['error']['code'], 'REQUEST_INVALID');
      expect(provider.called, isFalse);
    });

    test(
      'returns REQUEST_INVALID for malformed JSON and wrong content type',
      () async {
        final handler = _handler(_FakeRouteProvider([]));
        final malformed = await handler(
          Request(
            'POST',
            Uri.parse('http://localhost/api/v1/routes'),
            headers: const {'content-type': 'application/json'},
            body: '{bad json',
          ),
        );
        final wrongType = await handler(
          Request(
            'POST',
            Uri.parse('http://localhost/api/v1/routes'),
            headers: const {'content-type': 'text/plain'},
            body: '{}',
          ),
        );

        expect(malformed.statusCode, 400);
        expect(
          (jsonDecode(await malformed.readAsString()) as Map)['error']['code'],
          'REQUEST_INVALID',
        );
        expect(wrongType.statusCode, 400);
      },
    );

    test('maps internal failures to the approved public error code', () async {
      final provider = _FakeRouteProvider(
        [],
        error: const RouteFailureException(
          RouteFailure.locationNotFound,
          endpoint: RouteEndpoint.destination,
        ),
      );
      final response = await _handler(provider)(
        _post({
          'origin': {'query': 'Quito'},
          'destination': {'query': 'No existe'},
        }),
      );
      final body =
          jsonDecode(await response.readAsString()) as Map<String, dynamic>;
      final error = body['error'] as Map<String, dynamic>;

      expect(response.statusCode, 422);
      expect(error['code'], 'LOCATION_NOT_FOUND');
      expect(error['details']['endpoint'], 'destination');
      expect(error['retryable'], false);
    });

    test('returns INTERNAL_ERROR without leaking provider details', () async {
      final provider = _FakeRouteProvider(
        [],
        error: StateError('secret detail'),
      );
      final response = await _handler(provider)(
        _post({
          'origin': {'query': 'Quito'},
          'destination': {'query': 'Cuenca'},
        }),
      );
      final body = await response.readAsString();

      expect(response.statusCode, 500);
      expect(body, contains('INTERNAL_ERROR'));
      expect(body, isNot(contains('secret detail')));
    });

    test(
      'keeps INTERNAL_ERROR when the diagnostic writer itself throws',
      () async {
        final app = createApp(
          config: const BackendConfig(),
          routeProvider: _FakeRouteProvider(
            [],
            error: StateError('unexpected provider failure'),
          ),
          diagnosticWriter: (_) => throw StateError('diagnostic sink failure'),
        );

        final response = await app(
          _post({
            'origin': {'query': 'Quito'},
            'destination': {'query': 'Cuenca'},
          }),
        );
        final responseText = await response.readAsString();
        final body = jsonDecode(responseText) as Map<String, dynamic>;

        expect(response.statusCode, 500);
        expect(body['error']['code'], 'INTERNAL_ERROR');
        expect(responseText, isNot(contains('diagnostic sink failure')));
        expect(responseText, isNot(contains('unexpected provider failure')));
      },
    );

    test(
      'logs unexpected handler failures but keeps the HTTP error generic',
      () async {
        const apiKey = 'configured-test-key';
        const bearerCredential = 'test-bearer-credential';
        final diagnosticLines = <String>[];
        final logger = BackendDiagnosticLogger(
          sensitiveValues: const [apiKey, bearerCredential],
          writeLine: diagnosticLines.add,
        );
        final handler = createRoutesHandler(
          planRoutes: PlanRoutesUseCase(_FakeRouteProvider([])),
          requestIdFactory: () => throw StateError(
            'handler correlation failure GOOGLE_ROUTES_API_KEY=$apiKey '
            'Authorization: Bearer $bearerCredential',
          ),
          onUnexpectedError: (error, stackTrace) => logger.logUnexpected(
            context: 'RoutesHandler',
            error: error,
            stackTrace: stackTrace,
          ),
        );

        final response = await handler(
          _post({
            'origin': {'query': 'Quito'},
            'destination': {'query': 'Cuenca'},
          }),
        );
        final responseText = await response.readAsString();
        final body = jsonDecode(responseText) as Map<String, dynamic>;

        expect(response.statusCode, 500);
        expect(body['requestId'], 'req_unavailable');
        expect(body['error']['code'], 'INTERNAL_ERROR');
        expect(responseText, isNot(contains('handler correlation failure')));
        expect(responseText, isNot(contains(apiKey)));
        expect(responseText, isNot(contains(bearerCredential)));
        expect(diagnosticLines, hasLength(1));
        expect(diagnosticLines.single, contains('StateError'));
        expect(diagnosticLines.single, contains('handler correlation failure'));
        expect(diagnosticLines.single, contains('[REDACTED]'));
        expect(diagnosticLines.single, contains('#0'));
        expect(diagnosticLines.single, isNot(contains(apiKey)));
        expect(diagnosticLines.single, isNot(contains(bearerCredential)));
      },
    );

    test('rejects the wrong method and path', () async {
      final handler = _handler(_FakeRouteProvider([]));
      final wrongMethod = await handler(
        Request('GET', Uri.parse('http://localhost/api/v1/routes')),
      );
      final wrongPath = await handler(
        _post({
          'origin': {'query': 'Quito'},
          'destination': {'query': 'Cuenca'},
        }, path: '/other'),
      );

      expect(wrongMethod.statusCode, 405);
      expect(wrongMethod.headers['allow'], 'POST, OPTIONS');
      expect(wrongPath.statusCode, 404);
    });
  });

  test(
    'allows configured Web CORS preflight and rejects unknown origins',
    () async {
      final app = Pipeline()
          .addMiddleware(corsMiddleware(const ['https://wattway.example']))
          .addHandler(_handler(_FakeRouteProvider([])));
      final preflight = await app(
        Request(
          'OPTIONS',
          Uri.parse('http://localhost/api/v1/routes'),
          headers: const {
            'origin': 'https://wattway.example',
            'access-control-request-method': 'POST',
            'access-control-request-headers': 'content-type, accept',
          },
        ),
      );
      final denied = await app(
        Request(
          'OPTIONS',
          Uri.parse('http://localhost/api/v1/routes'),
          headers: const {
            'origin': 'https://unapproved.example',
            'access-control-request-method': 'POST',
          },
        ),
      );

      expect(preflight.statusCode, 204);
      expect(
        preflight.headers['access-control-allow-origin'],
        'https://wattway.example',
      );
      expect(
        preflight.headers['access-control-allow-methods'],
        'POST, OPTIONS',
      );
      expect(denied.statusCode, 403);
    },
  );
}

Handler _handler(RouteProvider provider) => createRoutesHandler(
  planRoutes: PlanRoutesUseCase(provider),
  requestIdFactory: () => 'req_test',
);

Request _post(Object? body, {String path = routesPath}) => Request(
  'POST',
  Uri.parse('http://localhost$path'),
  headers: const {'content-type': 'application/json'},
  body: body is String ? body : jsonEncode(body),
);

class _FakeRouteProvider implements RouteProvider {
  _FakeRouteProvider(this.routes, {this.error});

  final List<RouteOption> routes;
  final Object? error;
  RouteRequest? lastRequest;
  var called = false;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    called = true;
    lastRequest = request;
    if (error != null) throw error!;
    return routes;
  }
}
