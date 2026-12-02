import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'vehicle_profile.dart';

abstract interface class VehicleProfileStorage {
  Future<String?> readProfile();

  Future<void> writeProfile(String value);
}

class SharedPreferencesVehicleProfileStorage implements VehicleProfileStorage {
  SharedPreferencesVehicleProfileStorage({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _profileKey = 'wattway.vehicle_profile.v1';

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> readProfile() => _preferences.getString(_profileKey);

  @override
  Future<void> writeProfile(String value) =>
      _preferences.setString(_profileKey, value);
}

class VehicleProfileRepository {
  VehicleProfileRepository({VehicleProfileStorage? storage})
    : _storage = storage ?? SharedPreferencesVehicleProfileStorage();

  final VehicleProfileStorage _storage;

  Future<VehicleProfile?> load() async {
    final storedValue = await _storage.readProfile();
    if (storedValue == null) {
      return null;
    }

    final decoded = jsonDecode(storedValue);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('El perfil guardado no es válido.');
    }

    return VehicleProfile.fromJson(decoded);
  }

  Future<void> save(VehicleProfile profile) async {
    await _storage.writeProfile(jsonEncode(profile.toJson()));
  }
}
