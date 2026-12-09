import 'geo_coordinate.dart';
import 'station_connector.dart';
import 'station_source_record.dart';

/// Station attributes whose values can affect emergency search decisions.
enum StationAttribute {
  coordinates,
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
    this.coordinateValue,
    String? connectorId,
    StationConnector? connector,
  }) : connectorId = connectorId ?? connector?.id {
    final isCoordinateAttribute = attribute == StationAttribute.coordinates;
    if (isCoordinateAttribute != (coordinateValue != null)) {
      throw ArgumentError(
        'Coordinate attributes require a coordinate value, and other '
        'attributes must not have one.',
      );
    }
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
    if (attribute == StationAttribute.coordinates && verifiedAt == null) {
      throw ArgumentError('Coordinate evidence requires verifiedAt.');
    }
  }

  final StationAttribute attribute;
  final StationSourceRecord sourceRecord;
  final StationVerificationStatus verificationStatus;

  /// Attribute-level review date. Required for coordinate evidence; nullable
  /// for other attributes so incomplete imported evidence can be represented.
  final DateTime? verifiedAt;

  /// Exact coordinate pair supported by coordinate evidence; null otherwise.
  final GeoCoordinate? coordinateValue;

  /// Required for connector type and power; null for station-level attributes.
  ///
  /// This remains stable when a connector object is replaced with an updated
  /// immutable record. It must never be derived from list position or values.
  final String? connectorId;
}
