import 'package:flutter/material.dart';

import 'presentation/app.dart';
import 'app/app_dependencies.dart';

void main() {
  final dependencies = AppDependencies.createDefault();
  runApp(
    WattWayApp(
      loadVehicleProfile: dependencies.loadVehicleProfile,
      saveVehicleProfile: dependencies.saveVehicleProfile,
      planRoutes: dependencies.planRoutes,
      getCurrentLocation: dependencies.getCurrentLocation,
      searchEmergencyChargingStations:
          dependencies.searchEmergencyChargingStations,
    ),
  );
}
