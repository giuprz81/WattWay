import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wattway/data/datasources/http_route_data_source.dart';
import 'package:wattway/data/repositories/backend_route_repository.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/repositories/route_repository.dart';

void main() {
  group('BackendRouteRepository over a mocked HTTP datasource', () {
    test('posts the approved request and maps route units', () async {
      late http.Request sentRequest;
      final repository = _repository(
        MockClient((request) async {
          sentRequest = request;
          return _jsonResponse(200, {
            'requestId': 'req_1',
            'routes': [
              {
                'id': 'option-1',
                'distanceMeters': 100000,
                'durationSeconds': 7200,
              },
            ],
          });
        }),
      );

      final routes = await repository.findRoutes(_request);

      expect(sentRequest.method, 'POST');
      expect(
        sentRequest.url,
        Uri.parse('https://routes.example/api/v1/routes'),
      );
      expect(jsonDecode(sentRequest.body), {
        'origin': {'query': 'Quito, Ecuador'},
        'destination': {'query': 'Cuenca, Ecuador'},
      });
      expect(sentRequest.body, isNot(contains('Battery')));
      expect(routes.single.distanceKm, 100);
      expect(routes.single.duration, const Duration(hours: 2));
    });

    test('accepts a successful response with no route alternatives', () async {
      final repository = _repository(
        MockClient(
          (_) async =>
              _jsonResponse(200, {'requestId': 'req_empty', 'routes': []}),
        ),
      );

      expect(await repository.findRoutes(_request), isEmpty);
    });

    for (final (code, status, failure)
        in <(String, int, RouteRepositoryFailure)>[
          ('REQUEST_INVALID', 400, RouteRepositoryFailure.invalidRequest),
          ('invalidRequest', 400, RouteRepositoryFailure.invalidRequest),
          ('locationNotFound', 422, RouteRepositoryFailure.locationNotFound),
          ('locationAmbiguous', 422, RouteRepositoryFailure.locationAmbiguous),
          (
            'locationNotDrivable',
            422,
            RouteRepositoryFailure.locationNotDrivable,
          ),
          ('rateLimited', 429, RouteRepositoryFailure.rateLimited),
          (
            'ROUTE_SERVICE_UNAVAILABLE',
            503,
            RouteRepositoryFailure.unavailable,
          ),
          ('timeout', 504, RouteRepositoryFailure.timeout),
          ('invalidResponse', 502, RouteRepositoryFailure.invalidResponse),
          ('unexpected', 500, RouteRepositoryFailure.unexpected),
        ]) {
      test('maps $code to its semantic domain failure', () async {
        final repository = _repository(
          MockClient(
            (_) async => _jsonResponse(status, {
              'requestId': 'req_error',
              'error': {
                'code': code,
                'message': 'Backend-safe message',
                'retryable': false,
                'details': {'endpoint': 'destination'},
              },
            }),
          ),
        );

        await expectLater(
          repository.findRoutes(_request),
          throwsA(
            isA<RouteRepositoryException>()
                .having((error) => error.failure, 'failure', failure)
                .having(
                  (error) => error.endpoint,
                  'endpoint',
                  RouteRequestEndpoint.destination,
                ),
          ),
        );
      });
    }

    test('recognizes REQUEST_INVALID from its semantic code', () async {
      // A conflicting status keeps this from passing through the HTTP fallback.
      final repository = _repository(
        MockClient(
          (_) async => _jsonResponse(500, {
            'requestId': 'req_error',
            'error': {'code': 'REQUEST_INVALID', 'message': 'Invalid request'},
          }),
        ),
      );

      await expectLater(
        repository.findRoutes(_request),
        throwsA(
          isA<RouteRepositoryException>().having(
            (error) => error.failure,
            'failure',
            RouteRepositoryFailure.invalidRequest,
          ),
        ),
      );
    });

    test(
      'uses HTTP status as a fallback when an error body is malformed',
      () async {
        final repository = _repository(
          MockClient((_) async => http.Response('not json', 429)),
        );

        await expectLater(
          repository.findRoutes(_request),
          throwsA(
            isA<RouteRepositoryException>().having(
              (error) => error.failure,
              'failure',
              RouteRepositoryFailure.rateLimited,
            ),
          ),
        );
      },
    );

    test(
      'classifies a malformed successful response as invalidResponse',
      () async {
        final repository = _repository(
          MockClient((_) async => http.Response('{broken', 200)),
        );

        await expectLater(
          repository.findRoutes(_request),
          throwsA(
            isA<RouteRepositoryException>().having(
              (error) => error.failure,
              'failure',
              RouteRepositoryFailure.invalidResponse,
            ),
          ),
        );
      },
    );

    test('classifies an unsafe route option as invalidResponse', () async {
      final repository = _repository(
        MockClient(
          (_) async => _jsonResponse(200, {
            'requestId': 'req_1',
            'routes': [
              {'id': 'duplicate', 'distanceMeters': 1, 'durationSeconds': 1},
              {'id': 'duplicate', 'distanceMeters': 2, 'durationSeconds': 2},
            ],
          }),
        ),
      );

      await expectLater(
        repository.findRoutes(_request),
        throwsA(
          isA<RouteRepositoryException>().having(
            (error) => error.failure,
            'failure',
            RouteRepositoryFailure.invalidResponse,
          ),
        ),
      );
    });

    test('translates a transport timeout', () async {
      final repository = _repository(
        MockClient((_) async => throw TimeoutException('mock timeout')),
      );

      await expectLater(
        repository.findRoutes(_request),
        throwsA(
          isA<RouteRepositoryException>().having(
            (error) => error.failure,
            'failure',
            RouteRepositoryFailure.timeout,
          ),
        ),
      );
    });

    test('translates a client transport error to unavailable', () async {
      final repository = _repository(
        MockClient((_) async => throw http.ClientException('offline')),
      );

      await expectLater(
        repository.findRoutes(_request),
        throwsA(
          isA<RouteRepositoryException>().having(
            (error) => error.failure,
            'failure',
            RouteRepositoryFailure.unavailable,
          ),
        ),
      );
    });

    test('rejects invalid requests before making an HTTP request', () async {
      var calls = 0;
      final repository = _repository(
        MockClient((_) async {
          calls++;
          return _jsonResponse(200, {'requestId': 'r', 'routes': []});
        }),
      );

      await expectLater(
        repository.findRoutes(
          const RouteRequest(
            origin: RouteLocation(' '),
            destination: RouteLocation('Destino'),
            initialBatteryPercent: 80,
            minimumArrivalBatteryPercent: 15,
          ),
        ),
        throwsA(
          isA<RouteRepositoryException>()
              .having(
                (error) => error.failure,
                'failure',
                RouteRepositoryFailure.invalidRequest,
              )
              .having(
                (error) => error.endpoint,
                'endpoint',
                RouteRequestEndpoint.origin,
              ),
        ),
      );
      expect(calls, 0);
    });
  });
}

BackendRouteRepository _repository(http.Client client) =>
    BackendRouteRepository(
      HttpRouteDataSource(
        baseUri: Uri.parse('https://routes.example'),
        client: client,
      ),
    );

http.Response _jsonResponse(int status, Map<String, Object?> body) =>
    http.Response(jsonEncode(body), status);

const _request = RouteRequest(
  origin: RouteLocation('Quito, Ecuador'),
  destination: RouteLocation('Cuenca, Ecuador'),
  initialBatteryPercent: 80,
  minimumArrivalBatteryPercent: 15,
);
