import 'dart:convert';

import '../../domain/entities/vehicle_profile.dart';
import '../../domain/repositories/vehicle_profile_repository.dart';
import '../datasources/shared_preferences_vehicle_profile_storage.dart';
import '../datasources/vehicle_profile_storage.dart';
import '../models/vehicle_profile_model.dart';

class SharedPreferencesVehicleProfileRepository
    implements VehicleProfileRepository {
  SharedPreferencesVehicleProfileRepository({VehicleProfileStorage? storage})
    : _storage = storage ?? SharedPreferencesVehicleProfileStorage();

  final VehicleProfileStorage _storage;

  @override
  Future<VehicleProfile?> load() async {
    final storedValue = await _storage.readProfile();
    if (storedValue == null) {
      return null;
    }

    final decoded = jsonDecode(storedValue);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('El perfil guardado no es válido.');
    }

    return VehicleProfileModel.fromJson(decoded).toEntity();
  }

  @override
  Future<void> save(VehicleProfile profile) async {
    final model = VehicleProfileModel.fromEntity(profile);
    await _storage.writeProfile(jsonEncode(model.toJson()));
  }
}
