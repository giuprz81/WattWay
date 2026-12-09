import '../entities/charging_station.dart';
import '../entities/charging_station_access_type.dart';
import '../entities/charging_availability_observation.dart';
import '../entities/charging_point.dart';
import '../entities/connector_compatibility.dart';
import '../entities/connector_type.dart';
import '../entities/emergency_charging_candidate.dart';
import '../entities/emergency_charging_search_result.dart';
import '../entities/infrastructure_verification_status.dart';
import '../entities/station_attribute_evidence.dart';
import '../entities/station_connector.dart';
import '../entities/station_source_record.dart';
import 'connector_compatibility_policy.dart';

/// Applies evidence-based eligibility and deterministic emergency ordering.
class EmergencyChargingPriorityPolicy {
  const EmergencyChargingPriorityPolicy();

  static const Duration infrastructureEvidenceAge = Duration(days: 180);
  static const Duration accessEvidenceAge = Duration(days: 90);
  static const Duration connectorEvidenceAge = Duration(days: 90);
  static const Duration powerEvidenceAge = Duration(days: 90);
  static const Duration availabilityEvidenceAge = Duration(minutes: 60);
  static const double priorityDistanceBandMeters = 500;

  EmergencyChargingCandidate classify({
    required ChargingStation station,
    required double distanceMeters,
    required ConnectorCompatibilityEvaluation compatibility,
    required DateTime? evaluatedAt,
  }) {
    final issues = <EmergencyChargingCandidateIssue>[];
    final evidenceIssues = <EmergencyChargingEvidenceIssue>[];
    final warnings = <EmergencyChargingCandidateWarning>[];

    switch (station.infrastructureVerificationStatus) {
      case InfrastructureVerificationStatus.confirmed:
        _addAttributeEvidenceIssue(
          evidenceIssues,
          station: station,
          attribute: StationAttribute.infrastructure,
          connector: null,
          evaluatedAt: evaluatedAt,
          maxAge: infrastructureEvidenceAge,
          additionalDate: station.infrastructureVerificationAt,
        );
      case InfrastructureVerificationStatus.pending:
        issues.add(EmergencyChargingCandidateIssue.infrastructurePending);
      case InfrastructureVerificationStatus.notConfirmed:
        issues.add(EmergencyChargingCandidateIssue.infrastructureNotConfirmed);
    }

    if (station.accessType == ChargingStationAccessType.unknown) {
      issues.add(EmergencyChargingCandidateIssue.accessUnknown);
    } else {
      _addAttributeEvidenceIssue(
        evidenceIssues,
        station: station,
        attribute: StationAttribute.access,
        connector: null,
        evaluatedAt: evaluatedAt,
        maxAge: accessEvidenceAge,
      );
    }
    if (station.accessType == ChargingStationAccessType.customersOnly) {
      warnings.add(EmergencyChargingCandidateWarning.customerOnlyAccess);
    }

    final matchingConnectors = <StationConnector>[];
    var resolvedCompatibility = compatibility.compatibility;
    switch (compatibility.compatibility) {
      case ConnectorCompatibility.compatible:
        final invalidMatchingEvidence = <EmergencyChargingEvidenceIssue>[];
        for (final connector in compatibility.matchingConnectors) {
          final assessment = _assessAttributeEvidence(
            station: station,
            attribute: StationAttribute.connectorType,
            connectorId: connector.id,
            evaluatedAt: evaluatedAt,
            maxAge: connectorEvidenceAge,
          );
          if (assessment == null) {
            matchingConnectors.add(connector);
          } else {
            invalidMatchingEvidence.add(
              EmergencyChargingEvidenceIssue(
                attribute: StationAttribute.connectorType,
                reason: assessment,
                connector: connector,
              ),
            );
          }
        }
        if (matchingConnectors.isEmpty) {
          resolvedCompatibility = ConnectorCompatibility.unknown;
          issues.add(EmergencyChargingCandidateIssue.compatibilityUnknown);
          evidenceIssues.addAll(invalidMatchingEvidence);
        }
      case ConnectorCompatibility.incompatible:
        final connectors = _allConnectors(station);
        final inventoryIsClassifiable =
            station.connectorInformationCompleteness ==
                ConnectorInformationCompleteness.complete &&
            connectors.isNotEmpty &&
            connectors.every(_isConnectorTypeClassifiable);
        final invalidInventoryEvidence = <EmergencyChargingEvidenceIssue>[];
        if (inventoryIsClassifiable) {
          for (final connector in connectors) {
            final assessment = _assessAttributeEvidence(
              station: station,
              attribute: StationAttribute.connectorType,
              connectorId: connector.id,
              evaluatedAt: evaluatedAt,
              maxAge: connectorEvidenceAge,
            );
            if (assessment != null) {
              invalidInventoryEvidence.add(
                EmergencyChargingEvidenceIssue(
                  attribute: StationAttribute.connectorType,
                  reason: assessment,
                  connector: connector,
                ),
              );
            }
          }
        }
        if (!inventoryIsClassifiable || invalidInventoryEvidence.isNotEmpty) {
          resolvedCompatibility = ConnectorCompatibility.unknown;
          issues.add(EmergencyChargingCandidateIssue.compatibilityUnknown);
          evidenceIssues.addAll(invalidInventoryEvidence);
        } else {
          issues.add(EmergencyChargingCandidateIssue.incompatibleConnector);
        }
      case ConnectorCompatibility.unknown:
        issues.add(EmergencyChargingCandidateIssue.compatibilityUnknown);
    }

    final verifiedPowers = <double>[];
    var hasUnverifiedPower = false;
    for (final connector in matchingConnectors) {
      final power = connector.maxPowerKw;
      if (power == null) {
        hasUnverifiedPower = true;
        continue;
      }
      final assessment = _assessAttributeEvidence(
        station: station,
        attribute: StationAttribute.connectorPower,
        connectorId: connector.id,
        evaluatedAt: evaluatedAt,
        maxAge: powerEvidenceAge,
      );
      if (assessment == null) {
        verifiedPowers.add(power);
      } else {
        hasUnverifiedPower = true;
      }
    }
    if (verifiedPowers.isEmpty || hasUnverifiedPower) {
      warnings.add(EmergencyChargingCandidateWarning.powerNotVerified);
    }

    final availability = _assessStationAvailability(
      station: station,
      matchingConnectors: matchingConnectors,
      evaluatedAt: evaluatedAt,
    );
    if (availability.state == ConnectorAvailability.unknown) {
      warnings.add(EmergencyChargingCandidateWarning.availabilityUnconfirmed);
    } else if (availability.state == ConnectorAvailability.outOfService) {
      warnings.add(switch (availability.scope) {
        EmergencyChargingAvailabilityScope.station =>
          EmergencyChargingCandidateWarning.stationReportedOutOfService,
        EmergencyChargingAvailabilityScope.compatibleConnectors =>
          EmergencyChargingCandidateWarning
              .compatibleConnectorsReportedOutOfService,
        null => EmergencyChargingCandidateWarning.availabilityUnconfirmed,
      });
    }

    return EmergencyChargingCandidate(
      station: station,
      distanceMeters: distanceMeters,
      compatibility: resolvedCompatibility,
      matchingConnectors: matchingConnectors,
      issues: issues,
      evidenceIssues: evidenceIssues,
      warnings: warnings,
      verifiedMaxCompatiblePowerKw: verifiedPowers.isEmpty
          ? null
          : verifiedPowers.reduce(
              (first, second) => first > second ? first : second,
            ),
      observedAvailability: availability.state,
      availabilityObservedAt: availability.observedAt,
      availabilityScope: availability.scope,
    );
  }

  EmergencyChargingSearchResult order(
    Iterable<EmergencyChargingCandidate> candidates,
  ) {
    final recommendations = candidates
        .where((candidate) => candidate.isReliableRecommendation)
        .toList();
    final nonRecommended =
        candidates
            .where((candidate) => !candidate.isReliableRecommendation)
            .toList()
          ..sort(_compareDistanceThenId);

    final orderedRecommendations = <EmergencyChargingCandidate>[];
    for (final accessType in [
      ChargingStationAccessType.public,
      ChargingStationAccessType.customersOnly,
    ]) {
      orderedRecommendations.addAll(
        _orderDistanceGroups(
          recommendations
              .where((candidate) => candidate.station.accessType == accessType)
              .toList(),
        ),
      );
    }
    return EmergencyChargingSearchResult(
      recommendations: orderedRecommendations,
      nonRecommendedCandidates: nonRecommended,
    );
  }

  List<EmergencyChargingCandidate> _orderDistanceGroups(
    List<EmergencyChargingCandidate> candidates,
  ) {
    final remaining = candidates..sort(_compareDistanceThenId);
    final ordered = <EmergencyChargingCandidate>[];
    while (remaining.isNotEmpty) {
      final anchorDistance = remaining.first.distanceMeters;
      final group = remaining
          .takeWhile(
            (candidate) =>
                candidate.distanceMeters - anchorDistance <
                priorityDistanceBandMeters,
          )
          .toList();
      group.sort(_comparePowerThenDistanceThenId);
      ordered.addAll(group);
      remaining.removeRange(0, group.length);
    }
    return ordered;
  }

  int _comparePowerThenDistanceThenId(
    EmergencyChargingCandidate first,
    EmergencyChargingCandidate second,
  ) {
    final firstPower = first.verifiedMaxCompatiblePowerKw;
    final secondPower = second.verifiedMaxCompatiblePowerKw;
    if (firstPower != null && secondPower == null) return -1;
    if (firstPower == null && secondPower != null) return 1;
    if (firstPower != null && secondPower != null) {
      final powerComparison = secondPower.compareTo(firstPower);
      if (powerComparison != 0) return powerComparison;
    }
    return _compareDistanceThenId(first, second);
  }

  int _compareDistanceThenId(
    EmergencyChargingCandidate first,
    EmergencyChargingCandidate second,
  ) {
    final distanceComparison = first.distanceMeters.compareTo(
      second.distanceMeters,
    );
    if (distanceComparison != 0) return distanceComparison;
    return first.station.id.compareTo(second.station.id);
  }

  void _addAttributeEvidenceIssue(
    List<EmergencyChargingEvidenceIssue> issues, {
    required ChargingStation station,
    required StationAttribute attribute,
    required StationConnector? connector,
    required DateTime? evaluatedAt,
    required Duration maxAge,
    DateTime? additionalDate,
  }) {
    final assessment = _assessAttributeEvidence(
      station: station,
      attribute: attribute,
      connectorId: connector?.id,
      evaluatedAt: evaluatedAt,
      maxAge: maxAge,
    );
    if (assessment != null) {
      issues.add(
        EmergencyChargingEvidenceIssue(
          attribute: attribute,
          reason: assessment,
          connector: connector,
        ),
      );
      return;
    }
    if (additionalDate != null) {
      final dateAssessment = _assessDate(
        date: additionalDate,
        evaluatedAt: evaluatedAt,
        maxAge: maxAge,
      );
      if (dateAssessment != null) {
        issues.add(
          EmergencyChargingEvidenceIssue(
            attribute: attribute,
            reason: dateAssessment,
          ),
        );
      }
    }
  }

  EmergencyChargingEvidenceIssueReason? _assessAttributeEvidence({
    required ChargingStation station,
    required StationAttribute attribute,
    required String? connectorId,
    required DateTime? evaluatedAt,
    required Duration maxAge,
  }) {
    final evidence = station.attributeEvidence
        .where(
          (record) =>
              record.attribute == attribute &&
              record.connectorId == connectorId,
        )
        .toList(growable: false);
    if (evidence.isEmpty) {
      return EmergencyChargingEvidenceIssueReason.missing;
    }
    if (evaluatedAt == null) {
      return EmergencyChargingEvidenceIssueReason.evaluationTimeMissing;
    }

    final assessments = <EmergencyChargingEvidenceIssueReason>[];
    var hasValidEvidence = false;
    for (final record in evidence) {
      final statusAssessment = _statusAssessment(record);
      if (statusAssessment != null) {
        assessments.add(statusAssessment);
        continue;
      }
      final sourceDateAssessment = _assessDate(
        date: record.sourceRecord.lastVerifiedAt,
        evaluatedAt: evaluatedAt,
        maxAge: maxAge,
      );
      final attributeDateAssessment = _assessDate(
        date: record.verifiedAt,
        evaluatedAt: evaluatedAt,
        maxAge: maxAge,
      );
      final dateAssessment = sourceDateAssessment ?? attributeDateAssessment;
      if (dateAssessment == null) {
        hasValidEvidence = true;
      } else {
        assessments.add(dateAssessment);
      }
    }
    if (assessments.contains(EmergencyChargingEvidenceIssueReason.disputed)) {
      return EmergencyChargingEvidenceIssueReason.disputed;
    }
    if (hasValidEvidence) return null;
    return _mostRelevantAssessment(assessments);
  }

  EmergencyChargingEvidenceIssueReason? _statusAssessment(
    StationAttributeEvidence evidence,
  ) {
    final statuses = [
      evidence.verificationStatus,
      evidence.sourceRecord.verificationStatus,
    ];
    if (statuses.contains(StationVerificationStatus.disputed)) {
      return EmergencyChargingEvidenceIssueReason.disputed;
    }
    if (statuses.contains(StationVerificationStatus.stale)) {
      return EmergencyChargingEvidenceIssueReason.stale;
    }
    if (statuses.any(
      (status) => status != StationVerificationStatus.verified,
    )) {
      return EmergencyChargingEvidenceIssueReason.unverified;
    }
    return null;
  }

  EmergencyChargingEvidenceIssueReason? _assessDate({
    required DateTime? date,
    required DateTime? evaluatedAt,
    required Duration maxAge,
  }) {
    if (evaluatedAt == null) {
      return EmergencyChargingEvidenceIssueReason.evaluationTimeMissing;
    }
    if (date == null) {
      return EmergencyChargingEvidenceIssueReason.verificationDateMissing;
    }
    if (date.isAfter(evaluatedAt)) {
      return EmergencyChargingEvidenceIssueReason.futureDated;
    }
    if (evaluatedAt.difference(date) > maxAge) {
      return EmergencyChargingEvidenceIssueReason.stale;
    }
    return null;
  }

  EmergencyChargingEvidenceIssueReason _mostRelevantAssessment(
    List<EmergencyChargingEvidenceIssueReason> assessments,
  ) {
    const precedence = [
      EmergencyChargingEvidenceIssueReason.disputed,
      EmergencyChargingEvidenceIssueReason.futureDated,
      EmergencyChargingEvidenceIssueReason.verificationDateMissing,
      EmergencyChargingEvidenceIssueReason.stale,
      EmergencyChargingEvidenceIssueReason.unverified,
      EmergencyChargingEvidenceIssueReason.evaluationTimeMissing,
    ];
    return precedence.firstWhere(assessments.contains);
  }

  List<StationConnector> _allConnectors(ChargingStation station) => {
    ...?station.connectorSummaries,
    for (final point in station.chargingPoints ?? <ChargingPoint>[])
      ...?point.connectors,
  }.toList(growable: false);

  ({
    ConnectorAvailability state,
    DateTime? observedAt,
    EmergencyChargingAvailabilityScope? scope,
  })
  _assessStationAvailability({
    required ChargingStation station,
    required List<StationConnector> matchingConnectors,
    required DateTime? evaluatedAt,
  }) {
    const unknown = (
      state: ConnectorAvailability.unknown,
      observedAt: null,
      scope: null,
    );
    if (matchingConnectors.isEmpty || evaluatedAt == null) return unknown;
    if (station.connectorInformationCompleteness !=
        ConnectorInformationCompleteness.complete) {
      return unknown;
    }
    final inventory = _allConnectors(station);
    if (inventory.isEmpty ||
        inventory.any(
          (connector) => !_isConnectorTypeClassifiable(connector),
        )) {
      return unknown;
    }
    final allTypesVerified = inventory.every(
      (connector) =>
          _assessAttributeEvidence(
            station: station,
            attribute: StationAttribute.connectorType,
            connectorId: connector.id,
            evaluatedAt: evaluatedAt,
            maxAge: connectorEvidenceAge,
          ) ==
          null,
    );
    if (!allTypesVerified) return unknown;

    final stationObservations = _aggregateAvailabilityObservations(
      station.availabilityObservations.where(
        (observation) => observation.connectorId == null,
      ),
      evaluatedAt: evaluatedAt,
    );
    if (stationObservations.hasConflict) return unknown;

    final connectorStates = <ConnectorAvailability>[];
    final connectorDates = <DateTime>[];
    var connectorConflict = false;
    for (final connector in matchingConnectors) {
      final connectorId = connector.id;
      if (connectorId == null) return unknown;
      final assessment = _aggregateAvailabilityObservations(
        station.availabilityObservations.where(
          (observation) => observation.connectorId == connectorId,
        ),
        evaluatedAt: evaluatedAt,
      );
      if (assessment.hasConflict) {
        connectorConflict = true;
        break;
      }
      if (assessment.state == ConnectorAvailability.unknown ||
          assessment.observedAt == null) {
        connectorStates.clear();
        connectorDates.clear();
        break;
      }
      connectorStates.add(assessment.state);
      connectorDates.add(assessment.observedAt!);
    }
    if (connectorConflict) return unknown;

    var connectorState = ConnectorAvailability.unknown;
    DateTime? connectorObservedAt;
    if (connectorStates.length == matchingConnectors.length &&
        connectorStates.toSet().length == 1) {
      connectorState = connectorStates.first;
      connectorObservedAt = connectorDates.reduce(
        (first, second) => first.isBefore(second) ? first : second,
      );
    } else if (connectorStates.isNotEmpty &&
        connectorStates.toSet().length > 1) {
      return unknown;
    }

    final hasStationObservation =
        stationObservations.state != ConnectorAvailability.unknown &&
        stationObservations.observedAt != null;
    final hasConnectorObservation = connectorObservedAt != null;
    if (hasStationObservation && hasConnectorObservation) {
      if (stationObservations.state != connectorState) return unknown;
      return (
        state: connectorState,
        observedAt:
            stationObservations.observedAt!.isBefore(connectorObservedAt)
            ? stationObservations.observedAt
            : connectorObservedAt,
        scope: EmergencyChargingAvailabilityScope.compatibleConnectors,
      );
    }
    if (hasConnectorObservation) {
      return (
        state: connectorState,
        observedAt: connectorObservedAt,
        scope: EmergencyChargingAvailabilityScope.compatibleConnectors,
      );
    }
    if (hasStationObservation) {
      return (
        state: stationObservations.state,
        observedAt: stationObservations.observedAt,
        scope: EmergencyChargingAvailabilityScope.station,
      );
    }
    return unknown;
  }

  ({ConnectorAvailability state, DateTime? observedAt, bool hasConflict})
  _aggregateAvailabilityObservations(
    Iterable<ChargingAvailabilityObservation> observations, {
    required DateTime evaluatedAt,
  }) {
    final recent = observations
        .where(
          (observation) =>
              _assessDate(
                date: observation.observedAt,
                evaluatedAt: evaluatedAt,
                maxAge: availabilityEvidenceAge,
              ) ==
              null,
        )
        .toList(growable: false);
    if (recent.any(
      (observation) =>
          observation.verificationStatus ==
              StationVerificationStatus.disputed ||
          observation.sourceRecord.verificationStatus ==
              StationVerificationStatus.disputed,
    )) {
      return (
        state: ConnectorAvailability.unknown,
        observedAt: null,
        hasConflict: true,
      );
    }
    final verified = recent
        .where((observation) {
          if (observation.verificationStatus !=
                  StationVerificationStatus.verified ||
              observation.sourceRecord.verificationStatus !=
                  StationVerificationStatus.verified) {
            return false;
          }
          return _assessDate(
                date: observation.sourceRecord.lastVerifiedAt,
                evaluatedAt: evaluatedAt,
                maxAge: availabilityEvidenceAge,
              ) ==
              null;
        })
        .toList(growable: false);
    if (verified.isEmpty) {
      return (
        state: ConnectorAvailability.unknown,
        observedAt: null,
        hasConflict: false,
      );
    }
    final states = verified
        .map((observation) => observation.availability)
        .toSet();
    if (states.length != 1) {
      return (
        state: ConnectorAvailability.unknown,
        observedAt: null,
        hasConflict: true,
      );
    }
    final oldest = verified
        .map((observation) => observation.observedAt)
        .reduce((first, second) => first.isBefore(second) ? first : second);
    return (state: states.single, observedAt: oldest, hasConflict: false);
  }

  bool _isConnectorTypeClassifiable(StationConnector connector) =>
      connector.type != null &&
      (connector.type != ConnectorType.other ||
          connector.sourceTypeLabel?.trim().isNotEmpty == true);
}
