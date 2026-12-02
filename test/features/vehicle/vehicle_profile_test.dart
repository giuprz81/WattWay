import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/features/vehicle/vehicle_page.dart';
import 'package:wattway/features/vehicle/vehicle_profile.dart';
import 'package:wattway/features/vehicle/vehicle_profile_repository.dart';

void main() {
  group('VehicleProfile', () {
    test('serializa y recupera el nombre del conector Otro', () {
      final profile = _sampleProfile();
      final decoded =
          jsonDecode(jsonEncode(profile.toJson())) as Map<String, dynamic>;
      final restored = VehicleProfile.fromJson(decoded);

      expect(restored.connectors, profile.connectors);
      expect(restored.otherConnectorName, 'Conector de prueba');
      expect(restored.maxAcChargingPowerKw, 11);
      expect(restored.maxDcChargingPowerKw, 50);
    });
  });

  group('VehicleProfileRepository', () {
    test('conserva el perfil entre cargas del repositorio', () async {
      final storage = _MemoryVehicleProfileStorage();
      final repository = VehicleProfileRepository(storage: storage);
      final profile = _sampleProfile();

      await repository.save(profile);
      final restored = await VehicleProfileRepository(storage: storage).load();

      expect(restored?.brand, profile.brand);
      expect(restored?.connectors, profile.connectors);
      expect(restored?.otherConnectorName, 'Conector de prueba');
    });
  });

  testWidgets('registra un perfil y exige el nombre al elegir Otro', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = VehicleProfileRepository(
      storage: _MemoryVehicleProfileStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(home: VehiclePage(repository: repository)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aún no registras un vehículo'), findsOneWidget);
    await tester.tap(find.text('Registrar vehículo'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Guardar perfil'));
    await tester.tap(find.text('Guardar perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Este campo es obligatorio.'), findsNWidgets(4));
    expect(find.text('Selecciona al menos un conector.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('vehicle-brand')),
      'Marca de prueba',
    );
    await tester.enterText(
      find.byKey(const ValueKey('vehicle-model')),
      'Modelo de prueba',
    );
    await tester.enterText(
      find.byKey(const ValueKey('vehicle-battery-capacity')),
      '50',
    );
    await tester.enterText(
      find.byKey(const ValueKey('vehicle-consumption')),
      '15,5',
    );
    await tester.ensureVisible(find.text('Tipo 2 (Mennekes)'));
    await tester.tap(find.text('Tipo 2 (Mennekes)'));
    await tester.ensureVisible(find.text('Otro'));
    await tester.tap(find.text('Otro'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Guardar perfil'));
    await tester.tap(find.text('Guardar perfil'));
    await tester.pumpAndSettle();

    expect(find.text('Especifica el nombre del conector.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('vehicle-other-connector')),
      'Conector de prueba',
    );
    await tester.ensureVisible(find.text('Guardar perfil'));
    await tester.tap(find.text('Guardar perfil'));
    await tester.pumpAndSettle();

    expect(find.text('Marca de prueba Modelo de prueba'), findsOneWidget);
    expect(find.text('Otro: Conector de prueba'), findsOneWidget);
    expect(find.text('15,5 kWh/100 km'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(home: VehiclePage(repository: repository)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Otro: Conector de prueba'), findsOneWidget);

    await tester.tap(find.text('Editar vehículo'));
    await tester.pumpAndSettle();
    final otherConnectorField = tester.widget<TextFormField>(
      find.byKey(const ValueKey('vehicle-other-connector')),
    );
    expect(otherConnectorField.controller?.text, 'Conector de prueba');
    await tester.enterText(
      find.byKey(const ValueKey('vehicle-brand')),
      'Marca editada',
    );
    await tester.tap(find.text('Guardar perfil'));
    await tester.pumpAndSettle();

    expect(find.text('Marca editada Modelo de prueba'), findsOneWidget);
    expect((await repository.load())?.otherConnectorName, 'Conector de prueba');
  });
}

VehicleProfile _sampleProfile() {
  return VehicleProfile(
    brand: 'Marca de prueba',
    model: 'Modelo de prueba',
    year: 2025,
    batteryCapacityKwh: 50,
    averageConsumptionKwhPer100Km: 15.5,
    connectors: const [VehicleConnector.type2, VehicleConnector.other],
    maxAcChargingPowerKw: 11,
    maxDcChargingPowerKw: 50,
    otherConnectorName: 'Conector de prueba',
  );
}

class _MemoryVehicleProfileStorage implements VehicleProfileStorage {
  String? _storedProfile;

  @override
  Future<String?> readProfile() async => _storedProfile;

  @override
  Future<void> writeProfile(String value) async {
    _storedProfile = value;
  }
}
