import 'charging_station.dart';

class ChargingStationSearchResult {
  ChargingStationSearchResult({
    required List<ChargingStation> stations,
    this.nextCursor,
  }) : stations = List<ChargingStation>.unmodifiable(stations) {
    if (nextCursor != null && nextCursor!.trim().isEmpty) {
      throw ArgumentError.value(
        nextCursor,
        'nextCursor',
        'Must not be blank when provided.',
      );
    }
  }

  final List<ChargingStation> stations;
  final String? nextCursor;
}
