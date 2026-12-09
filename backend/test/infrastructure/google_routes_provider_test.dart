import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  group('GoogleRoutesProvider', () {
    test('sends the computeRoutes request and maps one route', () async {
      late http.Request sentRequest;
      final client = MockClient((request) async {
        sentRequest = request;
        return _jsonResponse({
          'routes': [
            {'distanceMeters': 12000, 'duration': '600s'},
          ],
        });
      });
      final provider = _provider(client);

      final routes = await provider.findRoutes(_request());

      expect(sentRequest.method, 'POST');
      expect(
        sentRequest.url,
        Uri.https('routes.googleapis.com', '/directions/v2:computeRoutes'),
      );
      expect(sentRequest.headers['x-goog-api-key'], 'test-secret');
      expect(
        sentRequest.headers['x-goog-fieldmask'],
        'routes.distanceMeters,routes.duration',
      );
      expect(jsonDecode(sentRequest.body), {
        'origin': {'address': 'Quito, Ecuador'},
        'destination': {'address': 'Cuenca, Ecuador'},
        'travelMode': 'DRIVE',
        'routingPreference': 'TRAFFIC_AWARE',
        'computeAlternativeRoutes': true,
        'regionCode': 'EC',
      });
      expect(routes, hasLength(1));
      expect(routes.single.id, 'route-1');
      expect(routes.single.distanceMeters, 12000);
      expect(routes.single.durationSeconds, 600);
      client.close();
    });

    test('returns only the routes received from Google', () async {
      final client = MockClient(
        (_) async => _jsonResponse({
          'routes': [
            {'distanceMeters': 1000, 'duration': '10s'},
            {'distanceMeters': 2000, 'duration': '20s'},
          ],
        }),
      );

      final routes = await _provider(client).findRoutes(_request());

      expect(routes.map((route) => route.id), ['route-1', 'route-2']);
      expect(routes.map((route) => route.distanceMeters), [1000, 2000]);
      expect(routes.map((route) => route.durationSeconds), [10, 20]);
      client.close();
    });

    test('preserves an empty routes list as a successful result', () async {
      final client = MockClient(
        (_) async => _jsonResponse({'routes': <Object?>[]}),
      );

      final routes = await _provider(client).findRoutes(_request());

      expect(routes, isEmpty);
      client.close();
    });

    test(
      'parses fractional duration seconds without changing distance units',
      () async {
        final client = MockClient(
          (_) async => _jsonResponse({
            'routes': [
              {'distanceMeters': 12500, 'duration': '65.5s'},
            ],
          }),
        );

        final route = (await _provider(client).findRoutes(_request())).single;

        expect(route.distanceMeters, 12500);
        expect(route.durationSeconds, 65.5);
        client.close();
      },
    );

    test('maps malformed JSON to invalid provider response', () async {
      final client = MockClient((_) async => http.Response('{not json', 200));

      await expectLater(
        _provider(client).findRoutes(_request()),
        throwsA(_failure(RouteFailure.routeServiceInvalidResponse)),
      );
      client.close();
    });

    test('maps HTTP errors without guessing location failures', () async {
      final cases = <int, RouteFailure>{
        429: RouteFailure.rateLimited,
        408: RouteFailure.routeServiceTimeout,
        504: RouteFailure.routeServiceTimeout,
        503: RouteFailure.routeServiceUnavailable,
        403: RouteFailure.routeServiceUnavailable,
      };

      for (final entry in cases.entries) {
        final client = MockClient((_) async => http.Response('', entry.key));
        await expectLater(
          _provider(client).findRoutes(_request()),
          throwsA(_failure(entry.value)),
          reason: 'HTTP ${entry.key}',
        );
        client.close();
      }
    });

    test('maps client timeout to route service timeout', () async {
      final pending = Completer<http.Response>();
      final client = MockClient((_) => pending.future);

      await expectLater(
        _provider(
          client,
          timeout: const Duration(milliseconds: 5),
        ).findRoutes(_request()),
        throwsA(_failure(RouteFailure.routeServiceTimeout)),
      );
      client.close();
    });

    test('maps transport failures to route service unavailable', () async {
      final client = MockClient((_) async {
        throw http.ClientException('private transport detail');
      });

      await expectLater(
        _provider(client).findRoutes(_request()),
        throwsA(_failure(RouteFailure.routeServiceUnavailable)),
      );
      client.close();
    });

    test('rejects invalid route metrics and duration values', () async {
      final invalidRoutes = <Object?>[
        {'distanceMeters': -1, 'duration': '10s'},
        {'distanceMeters': 1.5, 'duration': '10s'},
        {'distanceMeters': 100, 'duration': '-1s'},
        {'distanceMeters': 100, 'duration': '1.1234567890s'},
        {'distanceMeters': 100, 'duration': '9007199254741s'},
        {'duration': '10s'},
      ];

      for (final route in invalidRoutes) {
        final client = MockClient(
          (_) async => _jsonResponse({
            'routes': [route],
          }),
        );
        await expectLater(
          _provider(client).findRoutes(_request()),
          throwsA(_failure(RouteFailure.routeServiceInvalidResponse)),
        );
        client.close();
      }
    });

    test('does not call Google when the API key is missing', () async {
      var called = false;
      final client = MockClient((_) async {
        called = true;
        return _jsonResponse({'routes': <Object?>[]});
      });
      final provider = GoogleRoutesProvider(apiKey: null, client: client);

      await expectLater(
        provider.findRoutes(_request()),
        throwsA(_failure(RouteFailure.routeServiceUnavailable)),
      );

      expect(called, isFalse);
      client.close();
    });
  });

  group('Google provider public error translation', () {
    test(
      'exposes the approved public error code without upstream details',
      () async {
        final client = MockClient(
          (_) async => http.Response('private Google error detail', 429),
        );
        final app = createApp(
          config: const BackendConfig(googleRoutesApiKey: 'test-secret'),
          googleRoutesClient: client,
        );

        final response = await app(_postRequest());
        final responseText = await response.readAsString();
        final body = jsonDecode(responseText) as Map<String, dynamic>;

        expect(response.statusCode, 429);
        expect(body['error']['code'], 'RATE_LIMITED');
        expect(responseText, isNot(contains('private Google error detail')));
        expect(responseText, isNot(contains('test-secret')));
        client.close();
      },
    );

    test(
      'logs unexpected provider failures safely and returns INTERNAL_ERROR',
      () async {
        const apiKey = 'configured-google-test-key';
        const bearerCredential = 'private-test-bearer';
        final diagnosticLines = <String>[];
        final client = MockClient((_) async {
          throw StateError(
            'mock transport failure; GOOGLE_ROUTES_API_KEY=$apiKey; '
            'x-goog-api-key: $apiKey; Authorization: Bearer $bearerCredential',
          );
        });
        final app = createApp(
          config: const BackendConfig(googleRoutesApiKey: apiKey),
          googleRoutesClient: client,
          diagnosticWriter: diagnosticLines.add,
        );

        final response = await app(_postRequest());
        final responseText = await response.readAsString();
        final body = jsonDecode(responseText) as Map<String, dynamic>;

        expect(response.statusCode, 500);
        expect(body['error']['code'], 'INTERNAL_ERROR');
        expect(responseText, isNot(contains('mock transport failure')));
        expect(responseText, isNot(contains(apiKey)));
        expect(responseText, isNot(contains(bearerCredential)));
        expect(diagnosticLines, hasLength(1));
        expect(diagnosticLines.single, contains('PlanRoutesUseCase.call'));
        expect(diagnosticLines.single, contains('StateError'));
        expect(diagnosticLines.single, contains('mock transport failure'));
        expect(diagnosticLines.single, contains('[REDACTED]'));
        expect(diagnosticLines.single, contains('#0'));
        expect(diagnosticLines.single, isNot(contains(apiKey)));
        expect(diagnosticLines.single, isNot(contains(bearerCredential)));
        client.close();
      },
    );

    test(
      'records only upstream status when it maps to INTERNAL_ERROR',
      () async {
        const apiKey = 'configured-google-test-key';
        final diagnosticLines = <String>[];
        final client = MockClient(
          (_) async => http.Response(
            '{"error":{"message":"private upstream response detail"}}',
            400,
          ),
        );
        final app = createApp(
          config: const BackendConfig(googleRoutesApiKey: apiKey),
          googleRoutesClient: client,
          diagnosticWriter: diagnosticLines.add,
        );

        final response = await app(_postRequest());
        final responseText = await response.readAsString();
        final body = jsonDecode(responseText) as Map<String, dynamic>;

        expect(response.statusCode, 500);
        expect(body['error']['code'], 'INTERNAL_ERROR');
        expect(
          responseText,
          isNot(contains('private upstream response detail')),
        );
        expect(responseText, isNot(contains(apiKey)));
        expect(diagnosticLines, hasLength(1));
        expect(diagnosticLines.single, contains('HTTP 400'));
        expect(diagnosticLines.single, contains('internalError'));
        expect(
          diagnosticLines.single,
          contains('Response body and request details omitted'),
        );
        expect(
          diagnosticLines.single,
          isNot(contains('private upstream response detail')),
        );
        expect(diagnosticLines.single, isNot(contains(apiKey)));
        expect(diagnosticLines.single, isNot(contains('Quito')));
        client.close();
      },
    );

    test(
      'returns an empty public routes list when Google returns none',
      () async {
        final client = MockClient(
          (_) async => _jsonResponse({'routes': <Object?>[]}),
        );
        final app = createApp(
          config: const BackendConfig(googleRoutesApiKey: 'test-secret'),
          googleRoutesClient: client,
        );

        final response = await app(_postRequest());
        final body = jsonDecode(await response.readAsString()) as Map;

        expect(response.statusCode, 200);
        expect(body['routes'], isEmpty);
        client.close();
      },
    );

    test('maps invalid Google response to the approved public code', () async {
      final client = MockClient((_) async => http.Response('bad json', 200));
      final app = createApp(
        config: const BackendConfig(googleRoutesApiKey: 'test-secret'),
        googleRoutesClient: client,
      );

      final response = await app(_postRequest());
      final body = jsonDecode(await response.readAsString()) as Map;

      expect(response.statusCode, 502);
      expect(body['error']['code'], 'ROUTE_SERVICE_INVALID_RESPONSE');
      client.close();
    });
  });
}

GoogleRoutesProvider _provider(
  http.Client client, {
  Duration timeout = const Duration(seconds: 1),
}) => GoogleRoutesProvider(
  apiKey: 'test-secret',
  client: client,
  requestTimeout: timeout,
);

RouteRequest _request() => const RouteRequest(
  originQuery: 'Quito, Ecuador',
  destinationQuery: 'Cuenca, Ecuador',
);

http.Response _jsonResponse(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: const {'content-type': 'application/json'},
);

Request _postRequest() => Request(
  'POST',
  Uri.parse('http://localhost/api/v1/routes'),
  headers: const {'content-type': 'application/json'},
  body: jsonEncode({
    'origin': {'query': 'Quito, Ecuador'},
    'destination': {'query': 'Cuenca, Ecuador'},
  }),
);

Matcher _failure(RouteFailure failure) => isA<RouteFailureException>().having(
  (error) => error.failure,
  'failure',
  failure,
);
