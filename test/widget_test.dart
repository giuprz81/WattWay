import 'package:flutter_test/flutter_test.dart';

import 'package:wattway/presentation/app.dart';
import 'package:wattway/app/app_dependencies.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/repositories/vehicle_profile_repository.dart';

void main() {
  testWidgets('WattWay muestra su pantalla inicial', (
    WidgetTester tester,
  ) async {
    final dependencies = AppDependencies.createDefault(
      vehicleProfileRepository: _TestVehicleProfileRepository(),
    );
    await tester.pumpWidget(
      _buildApp(dependencies),
    );

    expect(find.text('WattWay'), findsOneWidget);
    expect(find.text('MOVILIDAD ELÉCTRICA EN ECUADOR'), findsOneWidget);
    expect(find.text('Planificar ruta'), findsOneWidget);
  });

  testWidgets('Cargadores opens the emergency charging search', (
    WidgetTester tester,
  ) async {
    final dependencies = AppDependencies.createDefault(
      vehicleProfileRepository: _TestVehicleProfileRepository(),
    );
    await tester.pumpWidget(
      _buildApp(dependencies),
    );

    await tester.tap(find.text('Cargadores'));
    await tester.pumpAndSettle();

    expect(find.text('Cargadores cercanos'), findsOneWidget);
    expect(find.text('Buscar cerca de mí'), findsOneWidget);
  });
}

WattWayApp _buildApp(AppDependencies dependencies) => WattWayApp(
  loadVehicleProfile: dependencies.loadVehicleProfile,
  saveVehicleProfile: dependencies.saveVehicleProfile,
  planRoutes: dependencies.planRoutes,
  getCurrentLocation: dependencies.getCurrentLocation,
  searchEmergencyChargingStations:
      dependencies.searchEmergencyChargingStations,
);

class _TestVehicleProfileRepository implements VehicleProfileRepository {
  @override
  Future<VehicleProfile?> load() async => null;

  @override
  Future<void> save(VehicleProfile profile) async {}
}
