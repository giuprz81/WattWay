import 'package:shared_preferences/shared_preferences.dart';

import 'vehicle_profile_storage.dart';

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
