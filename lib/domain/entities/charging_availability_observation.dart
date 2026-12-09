import 'station_connector.dart';
import 'station_source_record.dart';

/// A source-attributed observation of station or connector availability.
///
/// A null [connectorId] denotes a station-level report. A non-null ID denotes
/// a report about that specific connector record. Domain does not infer which
/// connectors a station-level report covers.
class ChargingAvailabilityObservation {
  ChargingAvailabilityObservation({
    required this.availability,
    required this.observedAt,
    required this.sourceRecord,
    required this.verificationStatus,
    this.connectorId,
  }) {
    if (availability == ConnectorAvailability.unknown) {
      throw ArgumentError.value(
        availability,
        'availability',
        'An observation must report a known state.',
      );
    }
    if (connectorId != null && connectorId!.trim().isEmpty) {
      throw ArgumentError.value(
        connectorId,
        'connectorId',
        'Must not be blank when provided.',
      );
    }
  }

  final ConnectorAvailability availability;
  final DateTime observedAt;
  final StationSourceRecord sourceRecord;
  final StationVerificationStatus verificationStatus;

  /// Null for a station-level report; otherwise a stable connector ID.
  final String? connectorId;
}
