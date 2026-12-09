import 'connector_type.dart';

enum ConnectorAvailability { unknown, available, occupied, outOfService }

/// Connector information at either point-level or aggregate-summary level.
class StationConnector {
  StationConnector({
    this.id,
    this.type,
    this.sourceTypeLabel,
    this.maxPowerKw,
    this.quantity,
    this.availability = ConnectorAvailability.unknown,
    this.availabilityObservedAt,
  }) {
    if (id != null && id!.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be blank when provided.');
    }
    if (sourceTypeLabel != null && sourceTypeLabel!.trim().isEmpty) {
      throw ArgumentError.value(
        sourceTypeLabel,
        'sourceTypeLabel',
        'Must not be blank when provided.',
      );
    }
    if (maxPowerKw != null && (!maxPowerKw!.isFinite || maxPowerKw! <= 0)) {
      throw ArgumentError.value(
        maxPowerKw,
        'maxPowerKw',
        'Must be finite and positive.',
      );
    }
    if (quantity != null && quantity! <= 0) {
      throw ArgumentError.value(quantity, 'quantity', 'Must be positive.');
    }
  }

  /// Stable identity from the source or catalog; never inferred by Domain.
  ///
  /// Null is retained for legacy and unclassified records. Such a connector
  /// cannot carry connector-specific verification evidence.
  final String? id;

  /// Null when the source label could not be normalized safely.
  final ConnectorType? type;

  /// Original source label, retained without trimming or rewriting.
  final String? sourceTypeLabel;

  /// Maximum power for this connector/group, never inferred from station power.
  final double? maxPowerKw;

  /// Number of connectors represented by this record, when reported.
  final int? quantity;

  /// Operational state, only meaningful when supplied by a trusted source.
  final ConnectorAvailability availability;
  final DateTime? availabilityObservedAt;
}
