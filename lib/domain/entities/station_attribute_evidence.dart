import 'station_connector.dart';
import 'station_source_record.dart';

/// Station attributes whose values can affect emergency search decisions.
enum StationAttribute {
  infrastructure,
  access,
  connectorType,
  connectorPower,
  availability,
}

/// Evidence linking one station attribute to its source and verification.
///
/// [verificationStatus] and [verifiedAt] describe this attribute-level
/// assessment. The referenced source retains its own independent status and
/// timestamps; both scopes are considered by the Domain policy.
class StationAttributeEvidence {
  StationAttributeEvidence({
    required this.attribute,
    required this.sourceRecord,
    required this.verificationStatus,
    this.verifiedAt,
    String? connectorId,
    StationConnector? connector,
  }) : connectorId = connectorId ?? connector?.id {
    final isConnectorAttribute =
        attribute == StationAttribute.connectorType ||
        attribute == StationAttribute.connectorPower;
    if (isConnectorAttribute != (this.connectorId != null) ||
        (!isConnectorAttribute && connector != null)) {
      throw ArgumentError(
        'Connector attributes require a connector ID; station attributes '
        'must not reference a connector.',
      );
    }
    if (connectorId != null &&
        connector != null &&
        connector.id != connectorId) {
      throw ArgumentError('Connector object and connectorId do not match.');
    }
    if (this.connectorId != null && this.connectorId!.trim().isEmpty) {
      throw ArgumentError.value(
        this.connectorId,
        'connectorId',
        'Must not be blank when provided.',
      );
    }
    if (attribute == StationAttribute.connectorType &&
        connector != null &&
        connector.type == null &&
        connector.sourceTypeLabel == null) {
      throw ArgumentError(
        'Connector type evidence cannot reference an unclassified connector.',
      );
    }
    if (attribute == StationAttribute.connectorPower &&
        connector != null &&
        connector.maxPowerKw == null) {
      throw ArgumentError(
        'Connector power evidence cannot reference a connector without '
        'reported power.',
      );
    }
  }

  final StationAttribute attribute;
  final StationSourceRecord sourceRecord;
  final StationVerificationStatus verificationStatus;

  /// Attribute-level review date; nullable so incomplete imported evidence can
  /// be represented and rejected safely by the policy.
  final DateTime? verifiedAt;

  /// Required for connector type and power; null for station-level attributes.
  ///
  /// This remains stable when a connector object is replaced with an updated
  /// immutable record. It must never be derived from list position or values.
  final String? connectorId;
}
