import 'charging_point.dart';
import 'charging_availability_observation.dart';
import 'charging_establishment_type.dart';
import 'charging_station_access_type.dart';
import 'geo_coordinate.dart';
import 'infrastructure_verification_status.dart';
import 'station_connector.dart';
import 'station_attribute_evidence.dart';
import 'station_source_record.dart';

/// Describes how complete the connector inventory is for a station record.
enum ConnectorInformationCompleteness { unknown, partial, complete }

/// A physical station record with provenance and explicitly optional details.
class ChargingStation {
  ChargingStation({
    required String id,
    required String countryCode,
    required List<StationSourceRecord> sources,
    this.name,
    this.establishmentType,
    this.accessType = ChargingStationAccessType.unknown,
    this.operatorName,
    this.address,
    this.city,
    this.province,
    this.coordinates,
    this.openingHours,
    this.accessConditions,
    this.additionalDetails,
    List<ChargingPoint>? chargingPoints,
    List<StationConnector>? connectorSummaries,
    List<ChargingAvailabilityObservation> availabilityObservations = const [],
    this.connectorInformationCompleteness =
        ConnectorInformationCompleteness.unknown,
    this.verificationStatus = StationVerificationStatus.unverified,
    this.lastVerifiedAt,
    this.infrastructureVerificationStatus =
        InfrastructureVerificationStatus.pending,
    this.infrastructureVerificationAt,
    List<StationAttributeEvidence> attributeEvidence = const [],
  }) : id = _nonBlank(id, 'id'),
       countryCode = _countryCode(countryCode),
       sources = List<StationSourceRecord>.unmodifiable(sources),
       chargingPoints = chargingPoints == null
           ? null
           : List<ChargingPoint>.unmodifiable(chargingPoints),
       connectorSummaries = connectorSummaries == null
           ? null
           : List<StationConnector>.unmodifiable(connectorSummaries),
       availabilityObservations =
           List<ChargingAvailabilityObservation>.unmodifiable(
             availabilityObservations,
           ),
       attributeEvidence = List<StationAttributeEvidence>.unmodifiable(
         attributeEvidence,
       ) {
    if (sources.isEmpty) {
      throw ArgumentError.value(
        sources,
        'sources',
        'At least one source is required.',
      );
    }
    _validateOptionalText(name, 'name');
    _validateOptionalText(operatorName, 'operatorName');
    _validateOptionalText(address, 'address');
    _validateOptionalText(city, 'city');
    _validateOptionalText(province, 'province');
    _validateOptionalText(openingHours, 'openingHours');
    _validateOptionalText(accessConditions, 'accessConditions');
    _validateOptionalText(additionalDetails, 'additionalDetails');
    if (verificationStatus == StationVerificationStatus.verified &&
        lastVerifiedAt == null) {
      throw ArgumentError('Verified stations require lastVerifiedAt.');
    }
    if (infrastructureVerificationStatus ==
            InfrastructureVerificationStatus.pending &&
        infrastructureVerificationAt != null) {
      throw ArgumentError(
        'Pending infrastructure verification must not have a verification date.',
      );
    }
    if (infrastructureVerificationStatus !=
            InfrastructureVerificationStatus.pending &&
        infrastructureVerificationAt == null) {
      throw ArgumentError(
        'Resolved infrastructure verification requires a verification date.',
      );
    }
    _validateAttributeEvidence();
  }

  final String id;
  final String? name;

  /// Null when older or unclassified records do not identify the site type.
  final ChargingEstablishmentType? establishmentType;

  /// Structured access classification; older records default to unknown.
  final ChargingStationAccessType accessType;
  final String? operatorName;
  final String? address;
  final String? city;
  final String? province;
  final String countryCode;
  final GeoCoordinate? coordinates;
  final String? openingHours;
  final String? accessConditions;
  final String? additionalDetails;

  /// Null means physical points were not reported; summaries are separate.
  final List<ChargingPoint>? chargingPoints;

  /// Aggregate counts/details that must not be expanded into fabricated points.
  final List<StationConnector>? connectorSummaries;

  /// Source-attributed availability observations, independent of station
  /// existence, access, connector compatibility, and infrastructure status.
  final List<ChargingAvailabilityObservation> availabilityObservations;
  final ConnectorInformationCompleteness connectorInformationCompleteness;
  final List<StationSourceRecord> sources;
  final StationVerificationStatus verificationStatus;
  final DateTime? lastVerifiedAt;

  /// Whether charging infrastructure at this establishment has been verified.
  final InfrastructureVerificationStatus infrastructureVerificationStatus;

  /// Date of the resolved infrastructure assessment; null while pending.
  final DateTime? infrastructureVerificationAt;

  /// Attribute-scoped provenance. References must point to objects owned by
  /// this station so Domain never guesses the source or connector relation.
  final List<StationAttributeEvidence> attributeEvidence;

  void _validateAttributeEvidence() {
    final chargingPointIds = <String>{};
    for (final point in chargingPoints ?? const <ChargingPoint>[]) {
      if (!chargingPointIds.add(point.id)) {
        throw ArgumentError(
          'Charging point IDs must be unique within a station.',
        );
      }
    }

    final stationConnectors = <StationConnector>[
      ...?connectorSummaries,
      for (final point in chargingPoints ?? <ChargingPoint>[])
        ...?point.connectors,
    ];
    final connectorsById = <String, StationConnector>{};
    for (final connector in stationConnectors) {
      final id = connector.id;
      if (id == null) continue;
      final existing = connectorsById[id];
      if (existing != null && !identical(existing, connector)) {
        throw ArgumentError('Connector IDs must be unique within a station.');
      }
      connectorsById[id] = connector;
    }
    for (final evidence in attributeEvidence) {
      if (!sources.any((source) => identical(source, evidence.sourceRecord))) {
        throw ArgumentError(
          'Attribute evidence must reference a source owned by the station.',
        );
      }
      final connectorId = evidence.connectorId;
      if (connectorId != null && !connectorsById.containsKey(connectorId)) {
        throw ArgumentError(
          'Connector evidence must reference an ID owned by the station.',
        );
      }
      if (evidence.attribute == StationAttribute.coordinates &&
          evidence.coordinateValue != coordinates) {
        throw ArgumentError(
          'Coordinate evidence must match the station coordinates exactly.',
        );
      }
      final connector = connectorId == null
          ? null
          : connectorsById[connectorId];
      if (evidence.attribute == StationAttribute.connectorType &&
          connector != null &&
          connector.type == null &&
          connector.sourceTypeLabel == null) {
        throw ArgumentError(
          'Connector type evidence must reference classifiable connector '
          'information.',
        );
      }
      if (evidence.attribute == StationAttribute.connectorPower &&
          connector?.maxPowerKw == null) {
        throw ArgumentError(
          'Connector power evidence must reference reported power.',
        );
      }
    }
    for (final observation in availabilityObservations) {
      if (!sources.any(
        (source) => identical(source, observation.sourceRecord),
      )) {
        throw ArgumentError(
          'Availability observations must reference a source owned by the '
          'station.',
        );
      }
      final connectorId = observation.connectorId;
      if (connectorId != null && !connectorsById.containsKey(connectorId)) {
        throw ArgumentError(
          'Availability observations must reference an ID owned by the '
          'station.',
        );
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ChargingStation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

String _nonBlank(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank.');
  }
  return value;
}

String _countryCode(String value) {
  final normalized = value.trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(normalized)) {
    throw ArgumentError.value(
      value,
      'countryCode',
      'Must be a two-letter code.',
    );
  }
  return normalized;
}

void _validateOptionalText(String? value, String name) {
  if (value != null && value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank when provided.');
  }
}
