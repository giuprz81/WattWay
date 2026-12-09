import 'charging_station.dart';
import 'charging_station_access_type.dart';
import 'connector_compatibility.dart';
import 'infrastructure_verification_status.dart';
import 'station_attribute_evidence.dart';
import 'station_connector.dart';

enum EmergencyChargingEvidenceIssueReason {
  missing,
  unverified,
  stale,
  disputed,
  futureDated,
  verificationDateMissing,
  evaluationTimeMissing,
}

/// Attribute-level evidence failure that explains why a candidate is withheld.
class EmergencyChargingEvidenceIssue {
  const EmergencyChargingEvidenceIssue({
    required this.attribute,
    required this.reason,
    this.connector,
  });

  final StationAttribute attribute;
  final EmergencyChargingEvidenceIssueReason reason;
  final StationConnector? connector;
}

enum EmergencyChargingCandidateWarning {
  customerOnlyAccess,
  powerNotVerified,
  availabilityUnconfirmed,
  stationReportedOutOfService,
  compatibleConnectorsReportedOutOfService,
}

/// Scope of the recent availability observation summarized for a candidate.
enum EmergencyChargingAvailabilityScope { station, compatibleConnectors }

/// Why a nearby record cannot be included among emergency recommendations.
enum EmergencyChargingCandidateIssue {
  infrastructurePending,
  infrastructureNotConfirmed,
  accessUnknown,
  compatibilityUnknown,
  incompatibleConnector,
}

/// A station and the Domain evidence used to assess it for emergency charging.
class EmergencyChargingCandidate {
  EmergencyChargingCandidate({
    required this.station,
    required this.distanceMeters,
    required this.compatibility,
    List<StationConnector> matchingConnectors = const [],
    List<EmergencyChargingCandidateIssue> issues = const [],
    List<EmergencyChargingEvidenceIssue> evidenceIssues = const [],
    List<EmergencyChargingCandidateWarning> warnings = const [],
    this.verifiedMaxCompatiblePowerKw,
    this.observedAvailability = ConnectorAvailability.unknown,
    this.availabilityObservedAt,
    this.availabilityScope,
  }) : matchingConnectors = List<StationConnector>.unmodifiable(
         matchingConnectors,
       ),
       issues = List<EmergencyChargingCandidateIssue>.unmodifiable(issues),
       evidenceIssues = List<EmergencyChargingEvidenceIssue>.unmodifiable(
         evidenceIssues,
       ),
       warnings = List<EmergencyChargingCandidateWarning>.unmodifiable(
         warnings,
       ) {
    if (!distanceMeters.isFinite || distanceMeters < 0) {
      throw ArgumentError.value(
        distanceMeters,
        'distanceMeters',
        'Must be finite and non-negative.',
      );
    }
    if (compatibility == ConnectorCompatibility.compatible &&
        this.matchingConnectors.isEmpty) {
      throw ArgumentError(
        'A compatible candidate requires matching connector evidence.',
      );
    }
    if (compatibility != ConnectorCompatibility.compatible &&
        this.matchingConnectors.isNotEmpty) {
      throw ArgumentError(
        'Only a compatible candidate can contain matching connectors.',
      );
    }
    if (this.issues.toSet().length != this.issues.length) {
      throw ArgumentError('Candidate issues must not contain duplicates.');
    }
    if (verifiedMaxCompatiblePowerKw != null &&
        (!verifiedMaxCompatiblePowerKw!.isFinite ||
            verifiedMaxCompatiblePowerKw! <= 0)) {
      throw ArgumentError.value(
        verifiedMaxCompatiblePowerKw,
        'verifiedMaxCompatiblePowerKw',
        'Must be finite and positive.',
      );
    }
    if ((observedAvailability == ConnectorAvailability.unknown) !=
            (availabilityObservedAt == null) ||
        (observedAvailability == ConnectorAvailability.unknown) !=
            (availabilityScope == null)) {
      throw ArgumentError(
        'A non-unknown availability assessment requires its date and scope.',
      );
    }
    if (this.issues.isEmpty &&
        this.evidenceIssues.isEmpty &&
        (compatibility != ConnectorCompatibility.compatible ||
            station.accessType == ChargingStationAccessType.unknown ||
            station.infrastructureVerificationStatus !=
                InfrastructureVerificationStatus.confirmed)) {
      throw ArgumentError(
        'A recommendation requires confirmed infrastructure, known access, '
        'and compatible connectors.',
      );
    }
  }

  final ChargingStation station;

  /// Straight-line Haversine distance in metres, not road distance.
  final double distanceMeters;

  final ConnectorCompatibility compatibility;

  /// Existing connector records that support a known compatibility match.
  /// Their presence does not assert operational availability.
  final List<StationConnector> matchingConnectors;

  final List<EmergencyChargingCandidateIssue> issues;

  final List<EmergencyChargingEvidenceIssue> evidenceIssues;

  /// Non-blocking caveats for Presentation; they do not imply availability.
  final List<EmergencyChargingCandidateWarning> warnings;

  /// Highest current verified power among compatible connectors, if known.
  final double? verifiedMaxCompatiblePowerKw;

  /// Recent aggregate report for the known compatible connectors, not a
  /// guarantee that the station remains in that state when the user arrives.
  final ConnectorAvailability observedAvailability;
  final DateTime? availabilityObservedAt;
  final EmergencyChargingAvailabilityScope? availabilityScope;

  /// Eligibility based on infrastructure, access, and connector evidence.
  /// This does not guarantee a connector is currently free or operational.
  bool get isReliableRecommendation => issues.isEmpty && evidenceIssues.isEmpty;

  /// Customers-only access is eligible but should be shown with a warning.
  bool get requiresCustomerAccess =>
      station.accessType == ChargingStationAccessType.customersOnly;
}
