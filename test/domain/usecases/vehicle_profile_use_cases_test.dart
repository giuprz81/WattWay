import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/repositories/vehicle_profile_repository.dart';
import 'package:wattway/domain/usecases/load_vehicle_profile_use_case.dart';
import 'package:wattway/domain/usecases/save_vehicle_profile_use_case.dart';

void main() {
  test('load use case returns the profile from its repository', () async {
    final profile = _profile();
    final repository = _FakeVehicleProfileRepository(profile);

    expect(await LoadVehicleProfileUseCase(repository)(), same(profile));
  });

  test('save use case delegates the profile to its repository', () async {
    final repository = _FakeVehicleProfileRepository(null);
    final profile = _profile();

    await SaveVehicleProfileUseCase(repository)(profile);

    expect(repository.profile, same(profile));
    expect(repository.saveCalls, 1);
  });
}

VehicleProfile _profile() => VehicleProfile(
  brand: 'Marca',
  model: 'Modelo',
  batteryCapacityKwh: 60,
  averageConsumptionKwhPer100Km: 15,
  connectors: const [ConnectorType.type2],
);

class _FakeVehicleProfileRepository implements VehicleProfileRepository {
  _FakeVehicleProfileRepository(this.profile);

  VehicleProfile? profile;
  int saveCalls = 0;

  @override
  Future<VehicleProfile?> load() async => profile;

  @override
  Future<void> save(VehicleProfile value) async {
    saveCalls++;
    profile = value;
  }
}
