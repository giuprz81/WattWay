import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  test(
    'maps internal failures to the fixed public error codes and HTTP statuses',
    () {
      const cases = <(RouteFailure, String, int)>[
        (RouteFailure.requestInvalid, 'REQUEST_INVALID', 400),
        (RouteFailure.locationNotFound, 'LOCATION_NOT_FOUND', 422),
        (RouteFailure.locationAmbiguous, 'LOCATION_AMBIGUOUS', 422),
        (RouteFailure.locationNotDrivable, 'LOCATION_NOT_DRIVABLE', 422),
        (RouteFailure.rateLimited, 'RATE_LIMITED', 429),
        (
          RouteFailure.routeServiceInvalidResponse,
          'ROUTE_SERVICE_INVALID_RESPONSE',
          502,
        ),
        (
          RouteFailure.routeServiceUnavailable,
          'ROUTE_SERVICE_UNAVAILABLE',
          503,
        ),
        (RouteFailure.routeServiceTimeout, 'ROUTE_SERVICE_TIMEOUT', 504),
        (RouteFailure.internalError, 'INTERNAL_ERROR', 500),
      ];

      for (final (failure, publicCode, status) in cases) {
        final dto = RouteApiErrorDto.fromFailure(
          RouteFailureException(failure),
        );
        expect(dto.code.value, publicCode);
        expect(statusCodeFor(dto.code), status);
      }
    },
  );

  test('includes endpoint details without exposing provider errors', () {
    final dto = RouteApiErrorDto.fromFailure(
      const RouteFailureException(
        RouteFailure.locationAmbiguous,
        endpoint: RouteEndpoint.origin,
      ),
    );

    expect(dto.toJson(), {
      'code': 'LOCATION_AMBIGUOUS',
      'message': 'La ubicación necesita más precisión.',
      'retryable': false,
      'details': {'endpoint': 'origin'},
    });
  });
}
