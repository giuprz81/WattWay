import 'station_connector.dart';

/// A physical charging point, created only when the source identifies one.
class ChargingPoint {
  ChargingPoint({
    required String id,
    this.sourceId,
    List<StationConnector>? connectors,
    this.availability = ConnectorAvailability.unknown,
    this.availabilityObservedAt,
  }) : id = _nonBlank(id, 'id'),
       connectors = connectors == null
           ? null
           : List<StationConnector>.unmodifiable(connectors) {
    if (sourceId != null && sourceId!.trim().isEmpty) {
      throw ArgumentError.value(sourceId, 'sourceId', 'Must not be blank.');
    }
  }

  final String id;

  /// Opaque point identifier carried from the source. It is not currently
  /// linked to a `StationSourceRecord.id` in the catalog model.
  final String? sourceId;

  /// Null means the source did not report connector details; empty means it
  /// explicitly reported no connectors for this point.
  final List<StationConnector>? connectors;
  final ConnectorAvailability availability;
  final DateTime? availabilityObservedAt;
}

String _nonBlank(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank.');
  }
  return value;
}
