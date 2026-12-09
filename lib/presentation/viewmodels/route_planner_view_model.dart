import 'package:flutter/foundation.dart';

import '../../domain/entities/route_request.dart';
import '../../domain/entities/vehicle_profile.dart';
import '../../domain/repositories/route_repository.dart';
import '../../domain/services/route_comparison.dart';
import '../../domain/services/route_energy_estimator.dart';
import '../../domain/usecases/load_vehicle_profile_use_case.dart';
import '../../domain/usecases/plan_routes_use_case.dart';

enum RoutePlannerStatus {
  loadingProfile,
  profileError,
  profileMissing,
  ready,
  loadingRoutes,
  success,
  empty,
  routeError,
}

enum RoutePlannerFailure {
  profileLoad,
  missingVehicleProfile,
  routeNotConfigured,
  invalidRequest,
  locationNotFound,
  locationAmbiguous,
  locationNotDrivable,
  rateLimited,
  routeTimeout,
  invalidRouteResponse,
  routeUnavailable,
  energyCalculation,
  routeService,
}

enum RoutePlannerNotice { requestEdited }

class RoutePlannerViewModel extends ChangeNotifier {
  RoutePlannerViewModel(this._loadVehicleProfile, this._planRoutes);

  final LoadVehicleProfileUseCase _loadVehicleProfile;
  final PlanRoutesUseCase _planRoutes;

  RoutePlannerStatus _status = RoutePlannerStatus.loadingProfile;
  RoutePlannerFailure? _failure;
  RouteRequestEndpoint? _failureEndpoint;
  RoutePlannerNotice? _notice;
  VehicleProfile? _vehicleProfile;
  RouteComparison? _comparison;
  RouteRequest? _displayedRequest;
  int _profileGeneration = 0;
  int _requestGeneration = 0;
  bool _disposed = false;

  RoutePlannerStatus get status => _status;
  RoutePlannerFailure? get failure => _failure;
  RouteRequestEndpoint? get failureEndpoint => _failureEndpoint;
  RoutePlannerNotice? get notice => _notice;
  VehicleProfile? get vehicleProfile => _vehicleProfile;
  RouteComparison? get comparison => _comparison;
  RouteRequest? get displayedRequest => _displayedRequest;
  bool get isLoadingProfile => _status == RoutePlannerStatus.loadingProfile;
  bool get isLoadingRoutes => _status == RoutePlannerStatus.loadingRoutes;

  Future<void> loadProfile() async {
    if (_disposed) return;
    final generation = ++_profileGeneration;
    _status = RoutePlannerStatus.loadingProfile;
    _failure = null;
    _failureEndpoint = null;
    _notice = null;
    notifyListeners();
    try {
      final profile = await _loadVehicleProfile();
      if (_disposed || generation != _profileGeneration) return;
      _vehicleProfile = profile;
      _status = profile == null
          ? RoutePlannerStatus.profileMissing
          : RoutePlannerStatus.ready;
      _failure = null;
    } catch (_) {
      if (_disposed || generation != _profileGeneration) return;
      _status = RoutePlannerStatus.profileError;
      _failure = RoutePlannerFailure.profileLoad;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> findRoutes(RouteRequest request) async {
    if (_disposed) return;
    final generation = ++_requestGeneration;
    _comparison = null;
    _displayedRequest = null;
    _failure = null;
    _failureEndpoint = null;
    _notice = null;
    if (_vehicleProfile == null) {
      _status = RoutePlannerStatus.routeError;
      _failure = RoutePlannerFailure.missingVehicleProfile;
      notifyListeners();
      return;
    }
    _status = RoutePlannerStatus.loadingRoutes;
    notifyListeners();
    try {
      final comparison = await _planRoutes(
        request: request,
        vehicleProfile: _vehicleProfile,
      );
      if (_disposed || generation != _requestGeneration) return;
      _comparison = comparison;
      _displayedRequest = request;
      _status = comparison.routes.isEmpty
          ? RoutePlannerStatus.empty
          : RoutePlannerStatus.success;
    } on RouteRequestValidationException catch (_) {
      if (_disposed || generation != _requestGeneration) return;
      _status = RoutePlannerStatus.routeError;
      _failure = RoutePlannerFailure.invalidRequest;
    } on RouteEnergyCalculationException catch (_) {
      if (_disposed || generation != _requestGeneration) return;
      _status = RoutePlannerStatus.routeError;
      _failure = RoutePlannerFailure.energyCalculation;
    } on RouteRepositoryException catch (error) {
      if (_disposed || generation != _requestGeneration) return;
      _status = RoutePlannerStatus.routeError;
      _failure = _mapRepositoryFailure(error.failure);
      _failureEndpoint = error.endpoint;
    } catch (_) {
      if (_disposed || generation != _requestGeneration) return;
      _status = RoutePlannerStatus.routeError;
      _failure = RoutePlannerFailure.routeService;
    }
    if (!_disposed) notifyListeners();
  }

  /// Invalidates an in-flight request and removes results tied to old inputs.
  void invalidateRequest() {
    if (_disposed) return;
    final wasLoading = isLoadingRoutes;
    ++_requestGeneration;
    _comparison = null;
    _displayedRequest = null;
    _failure = null;
    _failureEndpoint = null;
    _notice = wasLoading ? RoutePlannerNotice.requestEdited : null;
    _status = _vehicleProfile == null
        ? RoutePlannerStatus.profileMissing
        : RoutePlannerStatus.ready;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ++_profileGeneration;
    ++_requestGeneration;
    super.dispose();
  }

  RoutePlannerFailure _mapRepositoryFailure(
    RouteRepositoryFailure failure,
  ) => switch (failure) {
    RouteRepositoryFailure.notConfigured =>
      RoutePlannerFailure.routeNotConfigured,
    RouteRepositoryFailure.invalidRequest => RoutePlannerFailure.invalidRequest,
    RouteRepositoryFailure.locationNotFound =>
      RoutePlannerFailure.locationNotFound,
    RouteRepositoryFailure.locationAmbiguous =>
      RoutePlannerFailure.locationAmbiguous,
    RouteRepositoryFailure.locationNotDrivable =>
      RoutePlannerFailure.locationNotDrivable,
    RouteRepositoryFailure.rateLimited => RoutePlannerFailure.rateLimited,
    RouteRepositoryFailure.timeout => RoutePlannerFailure.routeTimeout,
    RouteRepositoryFailure.invalidResponse =>
      RoutePlannerFailure.invalidRouteResponse,
    RouteRepositoryFailure.unavailable => RoutePlannerFailure.routeUnavailable,
    RouteRepositoryFailure.unexpected => RoutePlannerFailure.routeService,
  };
}
