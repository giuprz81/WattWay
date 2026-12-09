import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_availability_observation.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/connector_compatibility.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/emergency_charging_candidate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_attribute_evidence.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/services/emergency_charging_priority_policy.dart';

void main() {
  final policy = const EmergencyChargingPriorityPolicy();
  final evaluatedAt = DateTime.utc(2026, 12, 9, 12);

  test('accepts evidence exactly at the inclusive 180-day limit', () {
    final boundary = evaluatedAt.subtract(const Duration(days: 180));
    final station = _station(
      id: 'infra-boundary',
      evaluatedAt: evaluatedAt,
      infrastructureAt: boundary,
      infrastructureEvidenceAt: boundary,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isTrue);
    expect(candidate.evidenceIssues, isEmpty);
  });

  test('rejects infrastructure evidence one instant older than its limit', () {
    final boundary = evaluatedAt
        .subtract(const Duration(days: 180))
        .subtract(const Duration(microseconds: 1));
    final station = _station(
      id: 'infra-expired',
      evaluatedAt: evaluatedAt,
      infrastructureAt: boundary,
      infrastructureEvidenceAt: boundary,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isFalse);
    expect(
      candidate.evidenceIssues,
      contains(
        isA<EmergencyChargingEvidenceIssue>().having(
          (issue) => issue.reason,
          'reason',
          EmergencyChargingEvidenceIssueReason.stale,
        ),
      ),
    );
  });

  test(
    'accepts access and connector evidence at the inclusive 90-day limit',
    () {
      final boundary = evaluatedAt.subtract(const Duration(days: 90));
      final station = _station(
        id: 'ninety-day-boundary',
        evaluatedAt: evaluatedAt,
        accessEvidenceAt: boundary,
        connectorEvidenceAt: boundary,
        sourceLastVerifiedAt: evaluatedAt,
      );

      expect(
        _classify(policy, station, evaluatedAt).isReliableRecommendation,
        isTrue,
      );
    },
  );

  test('expires access evidence one instant after the 90-day limit', () {
    final expiredAt = evaluatedAt
        .subtract(const Duration(days: 90))
        .subtract(const Duration(microseconds: 1));
    final station = _station(
      id: 'access-expired',
      evaluatedAt: evaluatedAt,
      accessEvidenceAt: expiredAt,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isFalse);
    expect(
      candidate.evidenceIssues,
      contains(
        isA<EmergencyChargingEvidenceIssue>().having(
          (issue) => issue.attribute,
          'attribute',
          StationAttribute.access,
        ),
      ),
    );
  });

  test('rejects a future date and evidence without an attribute date', () {
    final future = _station(
      id: 'future',
      evaluatedAt: evaluatedAt,
      accessEvidenceAt: evaluatedAt.add(const Duration(seconds: 1)),
      sourceLastVerifiedAt: evaluatedAt,
    );
    final missingDate = _station(
      id: 'missing-date',
      evaluatedAt: evaluatedAt,
      omitAccessEvidenceDate: true,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final futureCandidate = _classify(policy, future, evaluatedAt);
    final missingCandidate = _classify(policy, missingDate, evaluatedAt);

    expect(futureCandidate.isReliableRecommendation, isFalse);
    expect(
      futureCandidate.evidenceIssues,
      contains(
        isA<EmergencyChargingEvidenceIssue>().having(
          (issue) => issue.reason,
          'reason',
          EmergencyChargingEvidenceIssueReason.futureDated,
        ),
      ),
    );
    expect(missingCandidate.isReliableRecommendation, isFalse);
    expect(
      missingCandidate.evidenceIssues,
      contains(
        isA<EmergencyChargingEvidenceIssue>().having(
          (issue) => issue.reason,
          'reason',
          EmergencyChargingEvidenceIssueReason.verificationDateMissing,
        ),
      ),
    );
  });

  test('does not accept unverified, stale, or disputed access evidence', () {
    for (final status in [
      StationVerificationStatus.unverified,
      StationVerificationStatus.stale,
      StationVerificationStatus.disputed,
    ]) {
      final station = _station(
        id: 'access-${status.name}',
        evaluatedAt: evaluatedAt,
        accessEvidenceStatus: status,
        sourceLastVerifiedAt: evaluatedAt,
      );

      final candidate = _classify(policy, station, evaluatedAt);

      expect(candidate.isReliableRecommendation, isFalse, reason: status.name);
      expect(
        candidate.evidenceIssues,
        contains(
          isA<EmergencyChargingEvidenceIssue>().having(
            (issue) => issue.reason,
            'reason',
            switch (status) {
              StationVerificationStatus.unverified =>
                EmergencyChargingEvidenceIssueReason.unverified,
              StationVerificationStatus.stale =>
                EmergencyChargingEvidenceIssueReason.stale,
              StationVerificationStatus.disputed =>
                EmergencyChargingEvidenceIssueReason.disputed,
              StationVerificationStatus.verified =>
                EmergencyChargingEvidenceIssueReason.unverified,
            },
          ),
        ),
      );
    }
  });

  test('ignores aggregate stale status when attribute evidence is current', () {
    final station = _station(
      id: 'aggregate-stale',
      evaluatedAt: evaluatedAt,
      aggregateStatus: StationVerificationStatus.stale,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isTrue);
  });

  test('a stale source cannot be upgraded by verified attribute metadata', () {
    final station = _station(
      id: 'source-stale',
      evaluatedAt: evaluatedAt,
      sourceStatus: StationVerificationStatus.stale,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isFalse);
    expect(
      candidate.evidenceIssues,
      contains(
        isA<EmergencyChargingEvidenceIssue>().having(
          (issue) => issue.reason,
          'reason',
          EmergencyChargingEvidenceIssueReason.stale,
        ),
      ),
    );
  });

  test(
    'recent source update and import date do not replace WattWay review',
    () {
      final oldReview = evaluatedAt.subtract(const Duration(days: 91));
      final station = _station(
        id: 'source-review-stale',
        evaluatedAt: evaluatedAt,
        sourceLastVerifiedAt: oldReview,
        sourceUpdatedAt: evaluatedAt,
      );

      final candidate = _classify(policy, station, evaluatedAt);

      expect(candidate.isReliableRecommendation, isFalse);
      expect(
        candidate.evidenceIssues,
        contains(
          isA<EmergencyChargingEvidenceIssue>().having(
            (issue) => issue.reason,
            'reason',
            EmergencyChargingEvidenceIssueReason.stale,
          ),
        ),
      );
    },
  );

  test('a disputed power claim does not invalidate infrastructure/access', () {
    final connector = _connector(id: 'power-disputed-connector', power: 100);
    final station = _station(
      id: 'power-disputed',
      evaluatedAt: evaluatedAt,
      connectors: [connector],
      powerEvidenceStatus: StationVerificationStatus.disputed,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isTrue);
    expect(candidate.verifiedMaxCompatiblePowerKw, isNull);
    expect(
      candidate.warnings,
      contains(EmergencyChargingCandidateWarning.powerNotVerified),
    );
  });

  test('a dispute blocks only its attribute when another source disagrees', () {
    final primary = _source(evaluatedAt);
    final conflicting = _source(evaluatedAt);
    final connector = _connector(id: 'access-conflict-connector');
    final station = ChargingStation(
      id: 'access-conflict',
      countryCode: 'EC',
      sources: [primary, conflicting],
      accessType: ChargingStationAccessType.public,
      connectorSummaries: [connector],
      connectorInformationCompleteness:
          ConnectorInformationCompleteness.complete,
      infrastructureVerificationStatus:
          InfrastructureVerificationStatus.confirmed,
      infrastructureVerificationAt: evaluatedAt,
      attributeEvidence: [
        StationAttributeEvidence(
          attribute: StationAttribute.infrastructure,
          sourceRecord: primary,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
        ),
        StationAttributeEvidence(
          attribute: StationAttribute.access,
          sourceRecord: primary,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
        ),
        StationAttributeEvidence(
          attribute: StationAttribute.access,
          sourceRecord: conflicting,
          verificationStatus: StationVerificationStatus.disputed,
          verifiedAt: evaluatedAt,
        ),
        StationAttributeEvidence(
          attribute: StationAttribute.connectorType,
          sourceRecord: primary,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
          connectorId: connector.id,
        ),
      ],
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isFalse);
    expect(candidate.evidenceIssues.map((issue) => issue.attribute), [
      StationAttribute.access,
    ]);
  });

  test('only power evidence attached to the matching connector is used', () {
    final matching = _connector(id: 'matching', power: 50);
    final unrelated = _connector(
      id: 'unrelated',
      power: 300,
      type: ConnectorType.ccs2,
    );
    final station = _station(
      id: 'power-link',
      evaluatedAt: evaluatedAt,
      connectors: [matching, unrelated],
      powerEvidenceConnectors: [unrelated],
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = policy.classify(
      station: station,
      distanceMeters: 100,
      compatibility: ConnectorCompatibilityEvaluation(
        compatibility: ConnectorCompatibility.compatible,
        matchingConnectors: [matching],
      ),
      evaluatedAt: evaluatedAt,
    );

    expect(candidate.isReliableRecommendation, isTrue);
    expect(candidate.verifiedMaxCompatiblePowerKw, isNull);
    expect(
      candidate.warnings,
      contains(EmergencyChargingCandidateWarning.powerNotVerified),
    );
  });

  test('power on an incompatible connector cannot rank a candidate', () {
    final compatible = _connector(id: 'compatible', power: 22);
    final incompatible = _connector(
      id: 'incompatible',
      power: 350,
      type: ConnectorType.ccs2,
    );
    final station = _station(
      id: 'power-incompatible',
      evaluatedAt: evaluatedAt,
      connectors: [compatible, incompatible],
      powerEvidenceConnectors: [compatible, incompatible],
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = policy.classify(
      station: station,
      distanceMeters: 100,
      compatibility: ConnectorCompatibilityEvaluation(
        compatibility: ConnectorCompatibility.compatible,
        matchingConnectors: [compatible],
      ),
      evaluatedAt: evaluatedAt,
    );

    expect(candidate.verifiedMaxCompatiblePowerKw, 22);
  });

  test('power is rankable at the 90-day limit but not after it', () {
    final boundary = evaluatedAt.subtract(const Duration(days: 90));
    final freshStation = _station(
      id: 'power-boundary',
      evaluatedAt: evaluatedAt,
      connectors: [_connector(id: 'boundary-power', power: 100)],
      powerEvidenceAt: boundary,
      sourceLastVerifiedAt: evaluatedAt,
    );
    final staleStation = _station(
      id: 'power-expired',
      evaluatedAt: evaluatedAt,
      connectors: [_connector(id: 'stale-power', power: 200)],
      powerEvidenceAt: boundary.subtract(const Duration(microseconds: 1)),
      sourceLastVerifiedAt: evaluatedAt,
    );

    final fresh = _classify(policy, freshStation, evaluatedAt);
    final stale = _classify(policy, staleStation, evaluatedAt);

    expect(fresh.verifiedMaxCompatiblePowerKw, 100);
    expect(stale.verifiedMaxCompatiblePowerKw, isNull);
    expect(stale.isReliableRecommendation, isTrue);
    expect(
      stale.warnings,
      contains(EmergencyChargingCandidateWarning.powerNotVerified),
    );
  });

  test(
    'missing evaluation date fails closed without using the system clock',
    () {
      final station = _station(
        id: 'no-evaluation-date',
        evaluatedAt: evaluatedAt,
        sourceLastVerifiedAt: evaluatedAt,
      );

      final candidate = _classify(policy, station, null);

      expect(candidate.isReliableRecommendation, isFalse);
      expect(
        candidate.evidenceIssues,
        contains(
          isA<EmergencyChargingEvidenceIssue>().having(
            (issue) => issue.reason,
            'reason',
            EmergencyChargingEvidenceIssueReason.evaluationTimeMissing,
          ),
        ),
      );
    },
  );

  test('public access precedes customers-only even when farther away', () {
    final public = _candidate(
      policy,
      id: 'public',
      distanceMeters: 4000,
      evaluatedAt: evaluatedAt,
    );
    final customers = _candidate(
      policy,
      id: 'customers',
      distanceMeters: 1,
      access: ChargingStationAccessType.customersOnly,
      evaluatedAt: evaluatedAt,
    );

    final result = policy.order([customers, public]);

    expect(result.recommendations.map((item) => item.station.id), [
      'public',
      'customers',
    ]);
    expect(
      result.recommendations.last.warnings,
      contains(EmergencyChargingCandidateWarning.customerOnlyAccess),
    );
  });

  test('verified power ranks within an anchored distance band under 500 m', () {
    final nearest = _candidate(
      policy,
      id: 'nearest-low-power',
      distanceMeters: 100,
      power: 50,
      evaluatedAt: evaluatedAt,
    );
    final withinBand = _candidate(
      policy,
      id: 'within-band-high-power',
      distanceMeters: 499.9,
      power: 200,
      evaluatedAt: evaluatedAt,
    );
    final nextGroup = _candidate(
      policy,
      id: 'next-group-highest-power',
      distanceMeters: 600,
      power: 350,
      evaluatedAt: evaluatedAt,
    );

    final result = policy.order([nextGroup, nearest, withinBand]);

    expect(result.recommendations.map((item) => item.station.id), [
      'within-band-high-power',
      'nearest-low-power',
      'next-group-highest-power',
    ]);
  });

  test('a 500 m difference starts a new anchored distance group', () {
    final nearest = _candidate(
      policy,
      id: 'nearest',
      distanceMeters: 100,
      power: 10,
      evaluatedAt: evaluatedAt,
    );
    final exactly500m = _candidate(
      policy,
      id: 'exactly-500m',
      distanceMeters: 600,
      power: 500,
      evaluatedAt: evaluatedAt,
    );

    final result = policy.order([exactly500m, nearest]);

    expect(result.recommendations.map((item) => item.station.id), [
      'nearest',
      'exactly-500m',
    ]);
  });

  test('anchored groups avoid non-transitive pairwise ranking', () {
    final a = _candidate(
      policy,
      id: 'a-nearest',
      distanceMeters: 100,
      power: 50,
      evaluatedAt: evaluatedAt,
    );
    final b = _candidate(
      policy,
      id: 'b-middle',
      distanceMeters: 499,
      power: 200,
      evaluatedAt: evaluatedAt,
    );
    final c = _candidate(
      policy,
      id: 'c-far',
      distanceMeters: 898,
      power: 500,
      evaluatedAt: evaluatedAt,
    );

    final first = policy.order([c, b, a]);
    final second = policy.order([a, b, c]);

    expect(first.recommendations.map((item) => item.station.id), [
      'b-middle',
      'a-nearest',
      'c-far',
    ]);
    expect(
      second.recommendations.map((item) => item.station.id),
      first.recommendations.map((item) => item.station.id),
    );
  });

  test(
    'unverified or missing power stays eligible and sorts after verified',
    () {
      final verified = _candidate(
        policy,
        id: 'verified',
        distanceMeters: 100,
        power: 50,
        evaluatedAt: evaluatedAt,
      );
      final reportedOnly = _candidate(
        policy,
        id: 'reported-only',
        distanceMeters: 100,
        power: 350,
        includePowerEvidence: false,
        evaluatedAt: evaluatedAt,
      );
      final noPower = _candidate(
        policy,
        id: 'no-power',
        distanceMeters: 100,
        evaluatedAt: evaluatedAt,
      );

      final result = policy.order([noPower, reportedOnly, verified]);

      expect(result.recommendations.map((item) => item.station.id), [
        'verified',
        'no-power',
        'reported-only',
      ]);
      expect(reportedOnly.isReliableRecommendation, isTrue);
    },
  );

  test('power and distance ties resolve by ID deterministically', () {
    final z = _candidate(
      policy,
      id: 'z',
      distanceMeters: 20,
      power: 50,
      evaluatedAt: evaluatedAt,
    );
    final a = _candidate(
      policy,
      id: 'a',
      distanceMeters: 20,
      power: 50,
      evaluatedAt: evaluatedAt,
    );

    final result = policy.order([z, a]);

    expect(result.recommendations.map((item) => item.station.id), ['a', 'z']);
  });

  test(
    'availability is reported only with fresh evidence and observations',
    () {
      final available = _candidate(
        policy,
        id: 'available',
        evaluatedAt: evaluatedAt,
        availability: ConnectorAvailability.available,
        availabilityAt: evaluatedAt.subtract(const Duration(minutes: 59)),
        includeAvailabilityEvidence: true,
      );
      final expired = _candidate(
        policy,
        id: 'expired',
        evaluatedAt: evaluatedAt,
        availability: ConnectorAvailability.available,
        availabilityAt: evaluatedAt
            .subtract(const Duration(minutes: 60))
            .subtract(const Duration(microseconds: 1)),
        includeAvailabilityEvidence: true,
      );
      final noObservation = _candidate(
        policy,
        id: 'no-observation',
        evaluatedAt: evaluatedAt,
      );
      final occupied = _candidate(
        policy,
        id: 'occupied',
        evaluatedAt: evaluatedAt,
        availability: ConnectorAvailability.occupied,
        availabilityAt: evaluatedAt.subtract(const Duration(minutes: 20)),
        includeAvailabilityEvidence: true,
      );

      final candidates = [available, expired, noObservation];

      expect(
        candidates[0].observedAvailability,
        ConnectorAvailability.available,
      );
      expect(
        candidates[0].availabilityObservedAt,
        evaluatedAt.subtract(const Duration(minutes: 59)),
      );
      expect(candidates[1].observedAvailability, ConnectorAvailability.unknown);
      expect(candidates[2].observedAvailability, ConnectorAvailability.unknown);
      expect(candidates[0].isReliableRecommendation, isTrue);
      expect(occupied.observedAvailability, ConnectorAvailability.occupied);
    },
  );

  test('availability at exactly 60 minutes is fresh and all-out-of-service stays visible', () {
    final station = _station(
      id: 'all-out-of-service',
      evaluatedAt: evaluatedAt,
      connectors: [
        _connector(
          id: 'out-of-service-compatible',
          power: 50,
          availability: ConnectorAvailability.outOfService,
          availabilityAt: evaluatedAt.subtract(const Duration(minutes: 60)),
        ),
      ],
      includeAvailabilityEvidence: true,
      sourceLastVerifiedAt: evaluatedAt,
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isTrue);
    expect(candidate.observedAvailability, ConnectorAvailability.outOfService);
    expect(
      candidate.warnings,
      contains(
        EmergencyChargingCandidateWarning
            .compatibleConnectorsReportedOutOfService,
      ),
    );
  });

  test(
    'station-level availability is source-linked and marked with its scope',
    () {
      final source = _source(evaluatedAt);
      final connector = _connector(id: 'station-scope-connector');
      final station = ChargingStation(
        id: 'station-scope-availability',
        countryCode: 'EC',
        sources: [source],
        accessType: ChargingStationAccessType.public,
        connectorSummaries: [connector],
        connectorInformationCompleteness:
            ConnectorInformationCompleteness.complete,
        infrastructureVerificationStatus:
            InfrastructureVerificationStatus.confirmed,
        infrastructureVerificationAt: evaluatedAt,
        attributeEvidence: [
          StationAttributeEvidence(
            attribute: StationAttribute.infrastructure,
            sourceRecord: source,
            verificationStatus: StationVerificationStatus.verified,
            verifiedAt: evaluatedAt,
          ),
          StationAttributeEvidence(
            attribute: StationAttribute.access,
            sourceRecord: source,
            verificationStatus: StationVerificationStatus.verified,
            verifiedAt: evaluatedAt,
          ),
          StationAttributeEvidence(
            attribute: StationAttribute.connectorType,
            sourceRecord: source,
            verificationStatus: StationVerificationStatus.verified,
            verifiedAt: evaluatedAt,
            connectorId: connector.id,
          ),
        ],
        availabilityObservations: [
          ChargingAvailabilityObservation(
            availability: ConnectorAvailability.available,
            observedAt: evaluatedAt.subtract(const Duration(minutes: 10)),
            sourceRecord: source,
            verificationStatus: StationVerificationStatus.verified,
          ),
        ],
      );

      final candidate = _classify(policy, station, evaluatedAt);

      expect(candidate.observedAvailability, ConnectorAvailability.available);
      expect(
        candidate.availabilityScope,
        EmergencyChargingAvailabilityScope.station,
      );
      expect(candidate.isReliableRecommendation, isTrue);
    },
  );

  test('conflicting source-linked connector observations become unknown', () {
    final firstSource = _source(evaluatedAt);
    final secondSource = StationSourceRecord(
      sourceName: 'Second fixture source',
      importedAt: evaluatedAt,
      lastVerifiedAt: evaluatedAt,
      verificationStatus: StationVerificationStatus.verified,
    );
    final connector = _connector(id: 'conflicting-availability-connector');
    final station = ChargingStation(
      id: 'conflicting-availability',
      countryCode: 'EC',
      sources: [firstSource, secondSource],
      accessType: ChargingStationAccessType.public,
      connectorSummaries: [connector],
      connectorInformationCompleteness:
          ConnectorInformationCompleteness.complete,
      infrastructureVerificationStatus:
          InfrastructureVerificationStatus.confirmed,
      infrastructureVerificationAt: evaluatedAt,
      attributeEvidence: [
        StationAttributeEvidence(
          attribute: StationAttribute.infrastructure,
          sourceRecord: firstSource,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
        ),
        StationAttributeEvidence(
          attribute: StationAttribute.access,
          sourceRecord: firstSource,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
        ),
        StationAttributeEvidence(
          attribute: StationAttribute.connectorType,
          sourceRecord: firstSource,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
          connectorId: connector.id,
        ),
      ],
      availabilityObservations: [
        ChargingAvailabilityObservation(
          availability: ConnectorAvailability.available,
          observedAt: evaluatedAt,
          sourceRecord: firstSource,
          verificationStatus: StationVerificationStatus.verified,
          connectorId: connector.id,
        ),
        ChargingAvailabilityObservation(
          availability: ConnectorAvailability.outOfService,
          observedAt: evaluatedAt,
          sourceRecord: secondSource,
          verificationStatus: StationVerificationStatus.verified,
          connectorId: connector.id,
        ),
      ],
    );

    final candidate = _classify(policy, station, evaluatedAt);

    expect(candidate.isReliableRecommendation, isTrue);
    expect(candidate.observedAvailability, ConnectorAvailability.unknown);
    expect(candidate.availabilityObservedAt, isNull);
    expect(
      candidate.warnings,
      contains(EmergencyChargingCandidateWarning.availabilityUnconfirmed),
    );
  });

  test('future, stale, unverified, or absent availability is unknown', () {
    final future = _candidate(
      policy,
      id: 'future-availability',
      evaluatedAt: evaluatedAt,
      availability: ConnectorAvailability.outOfService,
      availabilityAt: evaluatedAt.add(const Duration(seconds: 1)),
      includeAvailabilityEvidence: true,
    );
    final disputedEvidence = _candidate(
      policy,
      id: 'disputed-availability',
      evaluatedAt: evaluatedAt,
      availability: ConnectorAvailability.outOfService,
      availabilityAt: evaluatedAt,
      availabilityEvidenceStatus: StationVerificationStatus.disputed,
      includeAvailabilityEvidence: true,
    );

    expect(future.observedAvailability, ConnectorAvailability.unknown);
    expect(
      disputedEvidence.observedAvailability,
      ConnectorAvailability.unknown,
    );
    expect(
      future.warnings,
      contains(EmergencyChargingCandidateWarning.availabilityUnconfirmed),
    );
  });
}

EmergencyChargingCandidate _candidate(
  EmergencyChargingPriorityPolicy policy, {
  required String id,
  double distanceMeters = 100,
  ChargingStationAccessType access = ChargingStationAccessType.public,
  double? power,
  bool includePowerEvidence = true,
  ConnectorAvailability availability = ConnectorAvailability.unknown,
  DateTime? availabilityAt,
  bool includeAvailabilityEvidence = false,
  StationVerificationStatus availabilityEvidenceStatus =
      StationVerificationStatus.verified,
  DateTime? evaluatedAt,
}) {
  final time = evaluatedAt ?? _evaluationTime;
  final connector = _connector(
    id: 'connector-$id',
    power: power,
    availability: availability,
    availabilityAt: availabilityAt,
  );
  final station = _station(
    id: id,
    evaluatedAt: time,
    connectors: [connector],
    access: access,
    includePowerEvidence: includePowerEvidence,
    availabilityEvidenceStatus: availabilityEvidenceStatus,
    includeAvailabilityEvidence: includeAvailabilityEvidence,
    sourceLastVerifiedAt: time,
  );
  return _classify(policy, station, time, distanceMeters: distanceMeters);
}

final _evaluationTime = DateTime.utc(2026, 12, 9, 12);

EmergencyChargingCandidate _classify(
  EmergencyChargingPriorityPolicy policy,
  ChargingStation station,
  DateTime? evaluatedAt, {
  double distanceMeters = 100,
}) {
  final matching = station.connectorSummaries ?? const <StationConnector>[];
  return policy.classify(
    station: station,
    distanceMeters: distanceMeters,
    compatibility: ConnectorCompatibilityEvaluation(
      compatibility: ConnectorCompatibility.compatible,
      matchingConnectors: matching,
    ),
    evaluatedAt: evaluatedAt,
  );
}

StationConnector _connector({
  required String id,
  ConnectorType type = ConnectorType.type2,
  double? power,
  ConnectorAvailability availability = ConnectorAvailability.unknown,
  DateTime? availabilityAt,
}) => StationConnector(
  id: id,
  type: type,
  maxPowerKw: power,
  availability: availability,
  availabilityObservedAt: availabilityAt,
);

ChargingStation _station({
  required String id,
  required DateTime evaluatedAt,
  List<StationConnector> connectors = const [],
  ChargingStationAccessType access = ChargingStationAccessType.public,
  InfrastructureVerificationStatus infrastructure =
      InfrastructureVerificationStatus.confirmed,
  DateTime? infrastructureAt,
  DateTime? infrastructureEvidenceAt,
  DateTime? accessEvidenceAt,
  DateTime? connectorEvidenceAt,
  DateTime? powerEvidenceAt,
  StationVerificationStatus infrastructureEvidenceStatus =
      StationVerificationStatus.verified,
  StationVerificationStatus accessEvidenceStatus =
      StationVerificationStatus.verified,
  StationVerificationStatus connectorEvidenceStatus =
      StationVerificationStatus.verified,
  StationVerificationStatus powerEvidenceStatus =
      StationVerificationStatus.verified,
  StationVerificationStatus availabilityEvidenceStatus =
      StationVerificationStatus.verified,
  DateTime? sourceLastVerifiedAt,
  StationVerificationStatus sourceStatus = StationVerificationStatus.verified,
  DateTime? sourceUpdatedAt,
  StationVerificationStatus aggregateStatus =
      StationVerificationStatus.unverified,
  bool includePowerEvidence = true,
  bool includeAvailabilityEvidence = false,
  bool omitAccessEvidenceDate = false,
  List<StationConnector>? powerEvidenceConnectors,
}) {
  final connectorRecords = connectors.isEmpty
      ? [_connector(id: 'default-$id')]
      : connectors;
  final source = StationSourceRecord(
    sourceName: 'Domain test source',
    importedAt: evaluatedAt,
    sourceUpdatedAt: sourceUpdatedAt,
    verificationStatus: sourceStatus,
    lastVerifiedAt: sourceStatus == StationVerificationStatus.verified
        ? sourceLastVerifiedAt ?? evaluatedAt
        : sourceLastVerifiedAt,
  );
  final evidence = <StationAttributeEvidence>[
    StationAttributeEvidence(
      attribute: StationAttribute.infrastructure,
      sourceRecord: source,
      verificationStatus: infrastructureEvidenceStatus,
      verifiedAt: infrastructureEvidenceAt ?? evaluatedAt,
    ),
    if (access != ChargingStationAccessType.unknown)
      StationAttributeEvidence(
        attribute: StationAttribute.access,
        sourceRecord: source,
        verificationStatus: accessEvidenceStatus,
        verifiedAt: omitAccessEvidenceDate
            ? null
            : accessEvidenceAt ?? evaluatedAt,
      ),
    for (final connector in connectorRecords)
      StationAttributeEvidence(
        attribute: StationAttribute.connectorType,
        sourceRecord: source,
        verificationStatus: connectorEvidenceStatus,
        verifiedAt: connectorEvidenceAt ?? evaluatedAt,
        connectorId: connector.id,
      ),
    if (includePowerEvidence)
      for (final connector in powerEvidenceConnectors ?? connectorRecords)
        if (connector.maxPowerKw != null)
          StationAttributeEvidence(
            attribute: StationAttribute.connectorPower,
            sourceRecord: source,
            verificationStatus: powerEvidenceStatus,
            verifiedAt: powerEvidenceAt ?? evaluatedAt,
            connectorId: connector.id,
          ),
  ];
  final availabilityObservations = includeAvailabilityEvidence
      ? [
          for (final connector in connectorRecords)
            if (connector.availability != ConnectorAvailability.unknown &&
                connector.availabilityObservedAt != null)
              ChargingAvailabilityObservation(
                availability: connector.availability,
                observedAt: connector.availabilityObservedAt!,
                sourceRecord: source,
                verificationStatus: availabilityEvidenceStatus,
                connectorId: connector.id,
              ),
        ]
      : const <ChargingAvailabilityObservation>[];
  return ChargingStation(
    id: id,
    countryCode: 'EC',
    sources: [source],
    connectorSummaries: connectorRecords,
    availabilityObservations: availabilityObservations,
    connectorInformationCompleteness: ConnectorInformationCompleteness.complete,
    accessType: access,
    verificationStatus: aggregateStatus,
    lastVerifiedAt: aggregateStatus == StationVerificationStatus.verified
        ? evaluatedAt
        : null,
    infrastructureVerificationStatus: infrastructure,
    infrastructureVerificationAt:
        infrastructure == InfrastructureVerificationStatus.pending
        ? null
        : infrastructureAt ?? evaluatedAt,
    attributeEvidence: evidence,
  );
}

StationSourceRecord _source(DateTime verifiedAt) => StationSourceRecord(
  sourceName: 'conflict test source',
  importedAt: verifiedAt,
  lastVerifiedAt: verifiedAt,
  verificationStatus: StationVerificationStatus.verified,
);
