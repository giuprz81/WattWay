import '../../domain/entities/route_option.dart';
import '../../domain/entities/route_request.dart';
import '../../domain/repositories/route_repository.dart';

class UnconfiguredRouteRepository implements RouteRepository {
  const UnconfiguredRouteRepository();

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    request.validate();
    throw const RouteRepositoryException(RouteRepositoryFailure.notConfigured);
  }
}
