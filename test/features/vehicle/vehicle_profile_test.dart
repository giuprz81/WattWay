import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/datasources/vehicle_profile_storage.dart';
import 'package:wattway/data/models/vehicle_profile_model.dart';
import 'package:wattway/data/repositories/shared_preferences_vehicle_profile_repository.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/usecases/load_vehicle_profile_use_case.dart';
import 'package:wattway/domain/usecases/save_vehicle_profile_use_case.dart';
import 'package:wattway/presentation/pages/vehicle_page.dart';

const _legacyProfileJson = '''
{
  "brand": "Fixture",
  "model": "Legacy",
  "year": 2024,
  "batteryCapacityKwh": 50.6,
  "averageConsumptionKwhPer100Km": 14.5,
  "connectors": ["type1", "type2", "ccs1", "ccs2", "chademo", "gbT", "nacs", "other"],
  "maxAcChargingPowerKw": 11.0,
  "maxDcChargingPowerKw": 50.0,
  "otherConnectorName": "Legacy fixture connector"
}
''';

const _legacyConnectorNames = [
  'type1',
  'type2',
  'ccs1',
  'ccs2',
  'chademo',
  'gbT',
  'nacs',
  'other',
];

void main() {
  group('VehicleProfile', () {
    test('loads and re-saves a literal legacy profile JSON', () {
      final legacyJson = jsonDecode(_legacyProfileJson) as Map<String, dynamic>;

      final profile = VehicleProfileModel.fromJson(legacyJson).toEntity();
      final serializedAgain = VehicleProfileModel.fromEntity(profile).toJson();

      expect(profile.connectors, ConnectorType.values);
      expect(profile.otherConnectorName, 'Legacy fixture connector');
      expect(serializedAgain['connectors'], _legacyConnectorNames);
      expect(serializedAgain['otherConnectorName'], 'Legacy fixture connector');
    });

    test('serializa y recupera el nombre del conector Otro', () {
      final profile = _sampleProfile();
      final model = VehicleProfileModel.fromEntity(profile);
      final decoded =
          jsonDecode(jsonEncode(model.toJson())) as Map<String, dynamic>;
      final restored = VehicleProfileModel.fromJson(decoded).toEntity();

      expect(restored.connectors, profile.connectors);
      expect(restored.otherConnectorName, 'Conector de prueba');
      expect(restored.maxAcChargingPowerKw, 11);
      expect(restored.maxDcChargingPowerKw, 50);
    });

    test('preserves legacy serialized connector names', () {
      final profile = VehicleProfile(
        brand: 'Fixture',
        model: 'Fixture',
        batteryCapacityKwh: 40,
        averageConsumptionKwhPer100Km: 15,
        connectors: ConnectorType.values,
        otherConnectorName: 'Custom fixture connector',
      );
      final model = VehicleProfileModel.fromEntity(profile);

      expect(model.toJson()['connectors'], _legacyConnectorNames);
      final restored = VehicleProfileModel.fromJson(model.toJson()).toEntity();
      expect(restored.connectors, ConnectorType.values);
      expect(restored.otherConnectorName, 'Custom fixture connector');
    });
  });

  group('VehicleProfileRepository', () {
    test(
      'saves and reloads every profile field and serialized connector',
      () async {
        final storage = _MemoryVehicleProfileStorage();
        final repository = SharedPreferencesVehicleProfileRepository(
          storage: storage,
        );
        final profile = _sampleProfile();

        await repository.save(profile);
        final storedJson =
            jsonDecode(storage.storedProfile!) as Map<String, dynamic>;
        final restored = await repository.load();

        expect(
          storedJson.keys,
          unorderedEquals([
            'brand',
            'model',
            'year',
            'batteryCapacityKwh',
            'averageConsumptionKwhPer100Km',
            'connectors',
            'maxAcChargingPowerKw',
            'maxDcChargingPowerKw',
            'otherConnectorName',
          ]),
        );
        expect(storedJson['connectors'], ['type2', 'other']);
        _expectProfileEquals(restored, profile);
      },
    );

    test(
      'saving an edited profile replaces the previous stored profile',
      () async {
        final storage = _MemoryVehicleProfileStorage();
        final repository = SharedPreferencesVehicleProfileRepository(
          storage: storage,
        );
        final editedProfile = VehicleProfile(
          brand: 'Marca editada',
          model: 'Modelo actualizado',
          year: 2026,
          batteryCapacityKwh: 72.4,
          averageConsumptionKwhPer100Km: 16.2,
          connectors: const [ConnectorType.ccs2, ConnectorType.nacs],
          maxAcChargingPowerKw: 22,
          maxDcChargingPowerKw: 120,
          otherConnectorName: null,
        );

        await repository.save(_sampleProfile());
        await repository.save(editedProfile);

        final storedJson =
            jsonDecode(storage.storedProfile!) as Map<String, dynamic>;
        expect(storedJson['brand'], 'Marca editada');
        expect(storedJson['connectors'], ['ccs2', 'nacs']);
        _expectProfileEquals(await repository.load(), editedProfile);
      },
    );

    test('saves and reloads null optional fields', () async {
      final storage = _MemoryVehicleProfileStorage();
      final repository = SharedPreferencesVehicleProfileRepository(
        storage: storage,
      );
      final profile = VehicleProfile(
        brand: 'Marca sin opcionales',
        model: 'Modelo básico',
        batteryCapacityKwh: 40,
        averageConsumptionKwhPer100Km: 15,
        connectors: const [ConnectorType.type2],
      );

      await repository.save(profile);

      final storedJson =
          jsonDecode(storage.storedProfile!) as Map<String, dynamic>;
      expect(storedJson['year'], isNull);
      expect(storedJson['maxAcChargingPowerKw'], isNull);
      expect(storedJson['maxDcChargingPowerKw'], isNull);
      expect(storedJson['otherConnectorName'], isNull);
      _expectProfileEquals(await repository.load(), profile);
    });

    test(
      'loads a legacy JSON value through the repository and preserves it',
      () async {
        final storage = _MemoryVehicleProfileStorage(_legacyProfileJson);
        final repository = SharedPreferencesVehicleProfileRepository(
          storage: storage,
        );

        final restored = await repository.load();

        expect(restored?.brand, 'Fixture');
        expect(restored?.model, 'Legacy');
        expect(restored?.year, 2024);
        expect(restored?.batteryCapacityKwh, 50.6);
        expect(restored?.averageConsumptionKwhPer100Km, 14.5);
        expect(restored?.connectors, ConnectorType.values);
        expect(restored?.otherConnectorName, 'Legacy fixture connector');
        expect(restored?.maxAcChargingPowerKw, 11);
        expect(restored?.maxDcChargingPowerKw, 50);

        await repository.save(restored!);
        final savedJson =
            jsonDecode(storage.storedProfile!) as Map<String, dynamic>;
        expect(savedJson['connectors'], _legacyConnectorNames);
        expect(savedJson['otherConnectorName'], 'Legacy fixture connector');
        _expectProfileEquals(await repository.load(), restored);
      },
    );

    test('returns null when no profile has been stored', () async {
      final repository = SharedPreferencesVehicleProfileRepository(
        storage: _MemoryVehicleProfileStorage(),
      );

      expect(await repository.load(), isNull);
    });

    test('propagates invalid JSON as a FormatException', () async {
      final repository = SharedPreferencesVehicleProfileRepository(
        storage: _MemoryVehicleProfileStorage('{invalid json'),
      );

      await expectLater(repository.load(), throwsA(isA<FormatException>()));
    });

    test('rejects non-object and incomplete stored data', () async {
      final nonObjectRepository = SharedPreferencesVehicleProfileRepository(
        storage: _MemoryVehicleProfileStorage('[]'),
      );
      await expectLater(
        nonObjectRepository.load(),
        throwsA(isA<FormatException>()),
      );

      final incompleteJson =
          jsonDecode(_legacyProfileJson) as Map<String, dynamic>;
      incompleteJson.remove('brand');
      final incompleteRepository = SharedPreferencesVehicleProfileRepository(
        storage: _MemoryVehicleProfileStorage(jsonEncode(incompleteJson)),
      );
      await expectLater(incompleteRepository.load(), throwsA(isA<TypeError>()));
    });

    test(
      'rejects connector names that are not in the persisted enum',
      () async {
        final malformedJson =
            jsonDecode(_legacyProfileJson) as Map<String, dynamic>;
        malformedJson['connectors'] = ['not-a-connector'];
        final repository = SharedPreferencesVehicleProfileRepository(
          storage: _MemoryVehicleProfileStorage(jsonEncode(malformedJson)),
        );

        await expectLater(repository.load(), throwsA(isA<ArgumentError>()));
      },
    );
  });

  testWidgets('registra un perfil y exige el nombre al elegir Otro', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = SharedPreferencesVehicleProfileRepository(
      storage: _MemoryVehicleProfileStorage(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: VehiclePage(
          loadVehicleProfile: LoadVehicleProfileUseCase(repository),
          saveVehicleProfile: SaveVehicleProfileUseCase(repository),
        ),
      ),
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
      MaterialApp(
        home: VehiclePage(
          loadVehicleProfile: LoadVehicleProfileUseCase(repository),
          saveVehicleProfile: SaveVehicleProfileUseCase(repository),
        ),
      ),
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
    connectors: const [ConnectorType.type2, ConnectorType.other],
    maxAcChargingPowerKw: 11,
    maxDcChargingPowerKw: 50,
    otherConnectorName: 'Conector de prueba',
  );
}

class _MemoryVehicleProfileStorage implements VehicleProfileStorage {
  _MemoryVehicleProfileStorage([this._storedProfile]);

  String? _storedProfile;

  String? get storedProfile => _storedProfile;

  @override
  Future<String?> readProfile() async => _storedProfile;

  @override
  Future<void> writeProfile(String value) async {
    _storedProfile = value;
  }
}

void _expectProfileEquals(VehicleProfile? actual, VehicleProfile expected) {
  expect(actual, isNotNull);
  expect(actual!.brand, expected.brand);
  expect(actual.model, expected.model);
  expect(actual.year, expected.year);
  expect(actual.batteryCapacityKwh, expected.batteryCapacityKwh);
  expect(
    actual.averageConsumptionKwhPer100Km,
    expected.averageConsumptionKwhPer100Km,
  );
  expect(actual.connectors, expected.connectors);
  expect(actual.maxAcChargingPowerKw, expected.maxAcChargingPowerKw);
  expect(actual.maxDcChargingPowerKw, expected.maxDcChargingPowerKw);
  expect(actual.otherConnectorName, expected.otherConnectorName);
}
