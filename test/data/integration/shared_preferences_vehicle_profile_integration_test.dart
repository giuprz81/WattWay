import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wattway/data/repositories/shared_preferences_vehicle_profile_repository.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';

const _profileStorageKey = 'wattway.vehicle_profile.v1';

void main() {
  if (!kIsWeb) return;

  late SharedPreferencesAsync preferences;
  late SharedPreferencesVehicleProfileRepository repository;

  setUp(() async {
    preferences = SharedPreferencesAsync();
    // Isolate each case by removing only WattWay's profile entry from the
    // browser's real shared-preferences store.
    await preferences.remove(_profileStorageKey);
    repository = SharedPreferencesVehicleProfileRepository();
  });

  tearDown(() async {
    await preferences.remove(_profileStorageKey);
  });

  test(
    'uses the production key and round-trips all fields through the plugin',
    () async {
      final profile = _completeProfile();

      await repository.save(profile);

      final storedJson = await preferences.getString(_profileStorageKey);
      expect(storedJson, isNotNull);
      final decoded = jsonDecode(storedJson!) as Map<String, dynamic>;
      expect(
        decoded.keys,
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
      expect(decoded['connectors'], ['type2', 'other']);
      expect(decoded['otherConnectorName'], 'CCS personalizado');

      // A fresh repository instance reads the same plugin-backed value.
      _expectProfileEquals(
        await SharedPreferencesVehicleProfileRepository().load(),
        profile,
      );
    },
  );

  test('overwrites the existing profile in the same plugin store', () async {
    await repository.save(_completeProfile());
    final replacement = VehicleProfile(
      brand: 'Marca nueva',
      model: 'Modelo reemplazado',
      year: 2026,
      batteryCapacityKwh: 74.2,
      averageConsumptionKwhPer100Km: 17.1,
      connectors: const [ConnectorType.ccs2],
      maxAcChargingPowerKw: 22,
      maxDcChargingPowerKw: 150,
      otherConnectorName: null,
    );

    await repository.save(replacement);

    final storedJson = jsonDecode(
      (await preferences.getString(_profileStorageKey))!,
    ) as Map<String, dynamic>;
    expect(storedJson['brand'], 'Marca nueva');
    expect(storedJson['connectors'], ['ccs2']);
    _expectProfileEquals(
      await SharedPreferencesVehicleProfileRepository().load(),
      replacement,
    );
  });

  test('round-trips null optional fields through the plugin', () async {
    final profile = VehicleProfile(
      brand: 'Marca básica',
      model: 'Modelo básico',
      batteryCapacityKwh: 40,
      averageConsumptionKwhPer100Km: 15,
      connectors: const [ConnectorType.type1],
    );

    await repository.save(profile);

    final storedJson = jsonDecode(
      (await preferences.getString(_profileStorageKey))!,
    ) as Map<String, dynamic>;
    expect(storedJson['year'], isNull);
    expect(storedJson['maxAcChargingPowerKw'], isNull);
    expect(storedJson['maxDcChargingPowerKw'], isNull);
    expect(storedJson['otherConnectorName'], isNull);
    _expectProfileEquals(
      await SharedPreferencesVehicleProfileRepository().load(),
      profile,
    );
  });
}

VehicleProfile _completeProfile() => VehicleProfile(
  brand: 'Marca de prueba',
  model: 'Modelo de prueba',
  year: 2025,
  batteryCapacityKwh: 50.6,
  averageConsumptionKwhPer100Km: 14.5,
  connectors: const [ConnectorType.type2, ConnectorType.other],
  maxAcChargingPowerKw: 11,
  maxDcChargingPowerKw: 50,
  otherConnectorName: 'CCS personalizado',
);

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
