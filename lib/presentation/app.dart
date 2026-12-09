import 'package:flutter/material.dart';

import '../domain/usecases/emergency_charging_search_use_case.dart';
import '../domain/usecases/get_current_location_use_case.dart';
import '../domain/usecases/load_vehicle_profile_use_case.dart';
import '../domain/usecases/plan_routes_use_case.dart';
import '../domain/usecases/save_vehicle_profile_use_case.dart';
import 'pages/home_page.dart';
import 'pages/emergency_charging_page.dart';
import 'pages/route_planner_page.dart';
import 'theme/app_theme.dart';
import 'pages/vehicle_page.dart';
import 'viewmodels/emergency_charging_view_model.dart';
import 'viewmodels/route_planner_view_model.dart';
import 'widgets/map_tile_source_config.dart';

class WattWayApp extends StatelessWidget {
  const WattWayApp({
    super.key,
    required this.loadVehicleProfile,
    required this.saveVehicleProfile,
    required this.planRoutes,
    required this.getCurrentLocation,
    required this.searchEmergencyChargingStations,
  });

  final LoadVehicleProfileUseCase loadVehicleProfile;
  final SaveVehicleProfileUseCase saveVehicleProfile;
  final PlanRoutesUseCase planRoutes;
  final GetCurrentLocationUseCase getCurrentLocation;
  final EmergencyChargingSearchUseCase searchEmergencyChargingStations;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WattWay',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: HomePage(
        emergencyChargingBuilder: (_) => EmergencyChargingPage(
          viewModelFactory: _createEmergencyChargingViewModel,
          vehiclePageBuilder: _buildVehiclePage,
          mapTileSource: MapTileSourceConfig.fromEnvironment(),
        ),
        routePlannerBuilder: (_) => RoutePlannerPage(
          viewModelFactory: _createRoutePlannerViewModel,
          vehiclePageBuilder: _buildVehiclePage,
        ),
        vehiclePageBuilder: (_) => _buildVehiclePage(),
      ),
    );
  }

  RoutePlannerViewModel _createRoutePlannerViewModel() =>
      RoutePlannerViewModel(loadVehicleProfile, planRoutes);

  EmergencyChargingViewModel _createEmergencyChargingViewModel() =>
      EmergencyChargingViewModel(
        getCurrentLocation,
        loadVehicleProfile,
        searchEmergencyChargingStations,
      );

  VehiclePage _buildVehiclePage() => VehiclePage(
    loadVehicleProfile: loadVehicleProfile,
    saveVehicleProfile: saveVehicleProfile,
  );
}
