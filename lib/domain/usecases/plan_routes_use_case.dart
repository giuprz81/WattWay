import '../entities/route_request.dart';
import '../entities/vehicle_profile.dart';
import '../repositories/route_repository.dart';
import '../services/route_comparison.dart';
import '../services/route_energy_estimator.dart';

class PlanRoutesUseCase {
  const PlanRoutesUseCase(
    this._routeRepository, {
    this._energyEstimator = const RouteEnergyEstimator(),
  });

  final RouteRepository _routeRepository;
  final RouteEnergyEstimator _energyEstimator;

  Future<RouteComparison> call({
    required RouteRequest request,
    required VehicleProfile? vehicleProfile,
  }) async {
    request.validate();
    if (vehicleProfile == null) {
      throw const PlanRoutesException(PlanRoutesFailure.missingVehicleProfile);
    }

    final routes = await _routeRepository.findRoutes(request);
    final evaluations = routes
        .map(
          (route) => RouteEvaluation(
            route: route,
            energy: _energyEstimator.estimate(
              route: route,
              request: request,
              vehicleProfile: vehicleProfile,
            ),
          ),
        )
        .toList(growable: false);
    return RouteComparison.evaluate(evaluations);
  }
}

enum PlanRoutesFailure { missingVehicleProfile }

class PlanRoutesException implements Exception {
  const PlanRoutesException(this.failure);

  final PlanRoutesFailure failure;
}
