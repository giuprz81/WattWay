import 'route_request.dart';

enum RouteFailure {
  requestInvalid,
  locationNotFound,
  locationAmbiguous,
  locationNotDrivable,
  rateLimited,
  routeServiceInvalidResponse,
  routeServiceUnavailable,
  routeServiceTimeout,
  internalError,
}

class RouteFailureException implements Exception {
  const RouteFailureException(this.failure, {this.endpoint});

  final RouteFailure failure;
  final RouteEndpoint? endpoint;
}

abstract interface class RouteProvider {
  Future<List<RouteOption>> findRoutes(RouteRequest request);
}
