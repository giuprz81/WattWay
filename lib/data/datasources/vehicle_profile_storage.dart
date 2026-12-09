abstract interface class VehicleProfileStorage {
  Future<String?> readProfile();

  Future<void> writeProfile(String value);
}
