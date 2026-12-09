import 'package:http/http.dart' as http;

import '../data/datasources/charging_station_asset_data_source.dart';
import '../data/datasources/geolocator_location_data_source.dart';
import '../data/datasources/http_route_data_source.dart';
import '../data/datasources/route_data_source.dart';
import '../data/repositories/backend_route_repository.dart';
import '../data/repositories/geolocator_device_location_repository.dart';
import '../data/repositories/local_charging_station_repository.dart';
import '../data/repositories/shared_preferences_vehicle_profile_repository.dart';
import '../data/repositories/unconfigured_route_repository.dart';
import '../domain/repositories/charging_station_repository.dart';
import '../domain/repositories/device_location_repository.dart';
import '../domain/repositories/route_repository.dart';
import '../domain/repositories/vehicle_profile_repository.dart';
import '../domain/services/connector_compatibility_policy.dart';
import '../domain/services/emergency_charging_priority_policy.dart';
import '../domain/services/geodesic_distance_calculator.dart';
import '../domain/services/route_energy_estimator.dart';
import '../domain/usecases/emergency_charging_search_use_case.dart';
import '../domain/usecases/get_current_location_use_case.dart';
import '../domain/usecases/get_charging_station_details_use_case.dart';
import '../domain/usecases/load_vehicle_profile_use_case.dart';
import '../domain/usecases/plan_routes_use_case.dart';
import '../domain/usecases/search_charging_stations_use_case.dart';
import '../domain/usecases/save_vehicle_profile_use_case.dart';

/// Application composition root: concrete Data implementations are wired here.
class AppDependencies {
  AppDependencies({
    required this.loadVehicleProfile,
    required this.saveVehicleProfile,
    required this.planRoutes,
    required this.searchChargingStations,
    required this.searchEmergencyChargingStations,
    required this.getChargingStationDetails,
    required this.getCurrentLocation,
  });

  final LoadVehicleProfileUseCase loadVehicleProfile;
  final SaveVehicleProfileUseCase saveVehicleProfile;
  final PlanRoutesUseCase planRoutes;
  final SearchChargingStationsUseCase searchChargingStations;
  final EmergencyChargingSearchUseCase searchEmergencyChargingStations;
  final GetChargingStationDetailsUseCase getChargingStationDetails;
  final GetCurrentLocationUseCase getCurrentLocation;

  factory AppDependencies.createDefault({
    VehicleProfileRepository? vehicleProfileRepository,
    RouteRepository? routeRepository,
    RouteDataSource? routeDataSource,
    http.Client? httpClient,
    Uri? backendBaseUri,
    ChargingStationRepository? chargingStationRepository,
    ChargingStationAssetDataSource? chargingStationAssetDataSource,
    DeviceLocationRepository? deviceLocationRepository,
    GeolocatorLocationDataSource? geolocatorLocationDataSource,
    DateTime Function()? evaluationTimeProvider,
  }) {
    final vehicleRepository =
        vehicleProfileRepository ?? SharedPreferencesVehicleProfileRepository();
    final routesRepository =
        routeRepository ??
        _createRouteRepository(
          routeDataSource: routeDataSource,
          httpClient: httpClient,
          backendBaseUri: backendBaseUri ?? _configuredBackendBaseUri(),
        );
    final stationRepository =
        chargingStationRepository ??
        LocalChargingStationRepository(
          chargingStationAssetDataSource ?? ChargingStationAssetDataSource(),
        );
    final locationRepository =
        deviceLocationRepository ??
        GeolocatorDeviceLocationRepository(
          geolocatorLocationDataSource ?? GeolocatorLocationDataSource(),
        );
    const connectorCompatibilityPolicy = ConnectorCompatibilityPolicy();
    const emergencyChargingPriorityPolicy = EmergencyChargingPriorityPolicy();
    const geodesicDistanceCalculator = GeodesicDistanceCalculator();
    return AppDependencies(
      loadVehicleProfile: LoadVehicleProfileUseCase(vehicleRepository),
      saveVehicleProfile: SaveVehicleProfileUseCase(vehicleRepository),
      planRoutes: PlanRoutesUseCase(
        routesRepository,
        energyEstimator: const RouteEnergyEstimator(),
      ),
      searchChargingStations: SearchChargingStationsUseCase(stationRepository),
      searchEmergencyChargingStations: EmergencyChargingSearchUseCase(
        stationRepository,
        compatibilityPolicy: connectorCompatibilityPolicy,
        priorityPolicy: emergencyChargingPriorityPolicy,
        distanceCalculator: geodesicDistanceCalculator,
        evaluationTimeProvider: evaluationTimeProvider ?? DateTime.now,
      ),
      getChargingStationDetails: GetChargingStationDetailsUseCase(
        stationRepository,
      ),
      getCurrentLocation: GetCurrentLocationUseCase(locationRepository),
    );
  }

  static RouteRepository _createRouteRepository({
    required RouteDataSource? routeDataSource,
    required http.Client? httpClient,
    required Uri? backendBaseUri,
  }) {
    if (routeDataSource != null) {
      return BackendRouteRepository(routeDataSource);
    }
    if (backendBaseUri == null) return const UnconfiguredRouteRepository();
    return BackendRouteRepository(
      HttpRouteDataSource(
        baseUri: backendBaseUri,
        client: httpClient ?? http.Client(),
      ),
    );
  }

  static Uri? _configuredBackendBaseUri() {
    const configuredUrl = String.fromEnvironment('WATTWAY_BACKEND_BASE_URL');
    if (configuredUrl.isEmpty) return null;
    return Uri.parse(configuredUrl);
  }
}
