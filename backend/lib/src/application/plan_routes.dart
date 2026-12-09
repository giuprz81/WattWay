import '../domain/route_provider.dart';
import '../domain/route_request.dart';

class PlanRoutesUseCase {
  const PlanRoutesUseCase(this._routeProvider);

  final RouteProvider _routeProvider;

  Future<List<RouteOption>> call(RouteRequest request) async {
    final invalidEndpoint = request.invalidEndpoint;
    if (invalidEndpoint != null) {
      throw RouteFailureException(
        RouteFailure.requestInvalid,
        endpoint: invalidEndpoint,
      );
    }

    late final List<RouteOption> routes;
    try {
      routes = await _routeProvider.findRoutes(request);
    } on RouteFailureException {
      rethrow;
    } catch (_) {
      throw const RouteFailureException(RouteFailure.internalError);
    }

    final routeIds = <String>{};
    for (final route in routes) {
      final durationSeconds = route.durationSeconds.toDouble();
      if (route.id.trim().isEmpty ||
          !routeIds.add(route.id) ||
          route.distanceMeters < 0 ||
          !durationSeconds.isFinite ||
          durationSeconds < 0) {
        throw const RouteFailureException(
          RouteFailure.routeServiceInvalidResponse,
        );
      }
    }
    return List.unmodifiable(routes);
  }
}
