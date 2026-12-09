import '../entities/route_option.dart';
import '../entities/route_request.dart';

abstract interface class RouteRepository {
  Future<List<RouteOption>> findRoutes(RouteRequest request);
}

enum RouteRepositoryFailure {
  notConfigured,
  invalidRequest,
  locationNotFound,
  locationAmbiguous,
  locationNotDrivable,
  rateLimited,
  unavailable,
  timeout,
  invalidResponse,
  unexpected,
}

enum RouteRequestEndpoint { origin, destination }

class RouteRepositoryException implements Exception {
  const RouteRepositoryException(this.failure, {this.endpoint});

  final RouteRepositoryFailure failure;
  final RouteRequestEndpoint? endpoint;
}
