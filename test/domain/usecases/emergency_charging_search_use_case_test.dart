import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/charging_station_search_criteria.dart';
import 'package:wattway/domain/entities/charging_station_search_result.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/connector_compatibility.dart';
import 'package:wattway/domain/entities/emergency_charging_candidate.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_attribute_evidence.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/repositories/charging_station_repository.dart';
import 'package:wattway/domain/services/connector_compatibility_policy.dart';
import 'package:wattway/domain/services/geodesic_distance_calculator.dart';
import 'package:wattway/domain/usecases/emergency_charging_search_use_case.dart';

final evaluatedAt = DateTime.utc(2026, 12, 9, 12);

void main() {
  final center = GeoCoordinate(latitude: 0, longitude: 0);
  final vehicle = _vehicle();

  test('returns a compatible public station as a recommendation', () async {
    final connector = StationConnector(
      id: 'public-compatible-connector',
      type: ConnectorType.type2,
    );
    final station = _station(
      id: 'public-compatible',
      offsetMeters: 1000,
      connectors: [connector],
      completeness: ConnectorInformationCompleteness.complete,
    );

    final result = await _useCase([
      ChargingStationSearchResult(stations: [station]),
    ])(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

    expect(result.recommendations, hasLength(1));
    final candidate = result.recommendations.single;
    expect(candidate.station, same(station));
    expect(candidate.compatibility, ConnectorCompatibility.compatible);
    expect(candidate.matchingConnectors, [same(connector)]);
    expect(candidate.isReliableRecommendation, isTrue);
    expect(candidate.requiresCustomerAccess, isFalse);
    expect(result.nonRecommendedCandidates, isEmpty);
    expect(() => result.recommendations.clear(), throwsUnsupportedError);
    expect(() => candidate.matchingConnectors.clear(), throwsUnsupportedError);
  });

  test('recommends customer-only access with an explicit condition', () async {
    final station = _station(
      id: 'customer-access',
      access: ChargingStationAccessType.customersOnly,
      connectors: [
        StationConnector(
          id: 'customer-access-connector',
          type: ConnectorType.type2,
        ),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );

    final result = await _useCase([
      ChargingStationSearchResult(stations: [station]),
    ])(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

    expect(result.recommendations.single.requiresCustomerAccess, isTrue);
    expect(
      result.recommendations.single.station.accessType,
      ChargingStationAccessType.customersOnly,
    );
  });

  test(
    'keeps incompatible, unknown, and unknown-access records separate',
    () async {
      final incompatible = _station(
        id: 'incompatible',
        offsetMeters: 100,
        connectors: [
          StationConnector(
            id: 'incompatible-connector',
            type: ConnectorType.ccs2,
          ),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );
      final unknownCompatibility = _station(
        id: 'unknown-compatibility',
        offsetMeters: 200,
      );
      final unknownAccess = _station(
        id: 'unknown-access',
        offsetMeters: 300,
        access: ChargingStationAccessType.unknown,
        connectors: [
          StationConnector(
            id: 'unknown-access-connector',
            type: ConnectorType.type2,
          ),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );

      final result = await _useCase([
        ChargingStationSearchResult(
          stations: [incompatible, unknownCompatibility, unknownAccess],
        ),
      ])(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

      expect(result.recommendations, isEmpty);
      final candidates = {
        for (final candidate in result.nonRecommendedCandidates)
          candidate.station.id: candidate,
      };
      expect(
        candidates['incompatible']!.issues,
        contains(EmergencyChargingCandidateIssue.incompatibleConnector),
      );
      expect(
        candidates['incompatible']!.compatibility,
        ConnectorCompatibility.incompatible,
      );
      expect(
        candidates['unknown-compatibility']!.issues,
        contains(EmergencyChargingCandidateIssue.compatibilityUnknown),
      );
      expect(
        candidates['unknown-compatibility']!.compatibility,
        ConnectorCompatibility.unknown,
      );
      expect(
        candidates['unknown-access']!.issues,
        contains(EmergencyChargingCandidateIssue.accessUnknown),
      );
    },
  );

  test('separates pending and not-confirmed infrastructure', () async {
    final pending = _station(
      id: 'pending',
      offsetMeters: 100,
      infrastructure: InfrastructureVerificationStatus.pending,
      connectors: [
        StationConnector(id: 'pending-connector', type: ConnectorType.type2),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );
    final notConfirmed = _station(
      id: 'not-confirmed',
      offsetMeters: 200,
      infrastructure: InfrastructureVerificationStatus.notConfirmed,
      connectors: [
        StationConnector(
          id: 'not-confirmed-connector',
          type: ConnectorType.type2,
        ),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );

    final result = await _useCase([
      ChargingStationSearchResult(stations: [pending, notConfirmed]),
    ])(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

    expect(result.recommendations, isEmpty);
    expect(
      result.nonRecommendedCandidates.first.issues,
      contains(EmergencyChargingCandidateIssue.infrastructurePending),
    );
    expect(
      result.nonRecommendedCandidates.last.issues,
      contains(EmergencyChargingCandidateIssue.infrastructureNotConfirmed),
    );
  });

  test(
    'sorts access, distance and ID without ranking reported power',
    () async {
      final sameDistance = 1000.0;
      final stations = [
        _station(
          id: 'customer-closest',
          offsetMeters: 10,
          access: ChargingStationAccessType.customersOnly,
          connectors: [
            StationConnector(
              id: 'customer-closest-connector',
              type: ConnectorType.type2,
            ),
          ],
          completeness: ConnectorInformationCompleteness.complete,
        ),
        _station(
          id: 'public-farther',
          offsetMeters: sameDistance + 1,
          connectors: [
            StationConnector(
              id: 'public-farther-connector',
              type: ConnectorType.type2,
              maxPowerKw: 1000,
            ),
          ],
          completeness: ConnectorInformationCompleteness.complete,
        ),
        _station(
          id: 'public-z',
          offsetMeters: sameDistance,
          connectors: [
            StationConnector(
              id: 'public-z-connector',
              type: ConnectorType.type2,
              maxPowerKw: 350,
            ),
          ],
          completeness: ConnectorInformationCompleteness.complete,
        ),
        _station(
          id: 'public-a',
          offsetMeters: sameDistance,
          connectors: [
            StationConnector(
              id: 'public-a-connector',
              type: ConnectorType.type2,
              maxPowerKw: 25,
            ),
          ],
          completeness: ConnectorInformationCompleteness.complete,
        ),
      ];

      final result = await _useCase([
        ChargingStationSearchResult(stations: stations),
      ])(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

      expect(result.recommendations.map((candidate) => candidate.station.id), [
        'public-a',
        'public-z',
        'public-farther',
        'customer-closest',
      ]);
    },
  );

  test(
    'reads all pages, removes duplicate IDs, and retains every page item',
    () async {
      final far = _station(
        id: 'far',
        offsetMeters: 4000,
        connectors: [
          StationConnector(id: 'far-connector', type: ConnectorType.type2),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );
      final near = _station(
        id: 'near',
        offsetMeters: 1000,
        connectors: [
          StationConnector(id: 'near-connector', type: ConnectorType.type2),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );
      final middle = _station(
        id: 'middle',
        offsetMeters: 2000,
        connectors: [
          StationConnector(id: 'middle-connector', type: ConnectorType.type2),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );
      final repository = _PagedRepository([
        ChargingStationSearchResult(
          stations: [far, near],
          nextCursor: 'page-2',
        ),
        ChargingStationSearchResult(stations: [near, middle]),
      ]);

      final result = await _search(repository)(
        currentLocation: center,
        radiusMeters: 5000,
        vehicle: vehicle,
      );

      expect(repository.criteria, hasLength(2));
      expect(repository.criteria.map((criteria) => criteria.cursor), [
        null,
        'page-2',
      ]);
      expect(
        repository.criteria.every(
          (criteria) => criteria.connectorTypes.isEmpty,
        ),
        isTrue,
      );
      expect(result.recommendations.map((candidate) => candidate.station.id), [
        'near',
        'middle',
        'far',
      ]);
    },
  );

  test('deduplicates same-ID records with identical data', () async {
    ChargingStation record() => _station(
      id: 'same-identical-record',
      connectors: [
        StationConnector(
          id: 'same-identical-connector',
          type: ConnectorType.type2,
        ),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );

    final first = record();
    final equivalent = record();
    final result = await _search(
      _PagedRepository([
        ChargingStationSearchResult(stations: [first, equivalent]),
      ]),
    )(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

    expect(result.recommendations, hasLength(1));
    expect(result.recommendations.single.station.id, first.id);
  });

  test(
    'rejects conflicting same-ID records independent of input order',
    () async {
      final first = _station(
        id: 'same-conflicting-record',
        address: 'Address A',
        connectors: [
          StationConnector(
            id: 'same-conflicting-connector',
            type: ConnectorType.type2,
          ),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );
      final conflicting = _station(
        id: first.id,
        address: 'Address B',
        connectors: [
          StationConnector(
            id: 'same-conflicting-connector',
            type: ConnectorType.type2,
          ),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );

      for (final stations in [
        [first, conflicting],
        [conflicting, first],
      ]) {
        await expectLater(
          _search(
            _PagedRepository([ChargingStationSearchResult(stations: stations)]),
          )(currentLocation: center, radiusMeters: 5000, vehicle: vehicle),
          throwsA(
            isA<EmergencyChargingSearchException>()
                .having(
                  (error) => error.failure,
                  'failure',
                  EmergencyChargingSearchFailure.conflictingStationId,
                )
                .having((error) => error.stationId, 'stationId', first.id),
          ),
        );
      }
    },
  );

  test('samples the injected evaluation time once per search', () async {
    final station = _station(
      id: 'clocked-search',
      connectors: [
        StationConnector(id: 'clocked-connector', type: ConnectorType.type2),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );
    final times = [evaluatedAt, evaluatedAt.add(const Duration(days: 181))];
    var clockCalls = 0;
    final repository = _PagedRepository([
      ChargingStationSearchResult(stations: [station]),
      ChargingStationSearchResult(stations: [station]),
    ]);
    final useCase = EmergencyChargingSearchUseCase(
      repository,
      evaluationTimeProvider: () => times[clockCalls++],
    );

    final firstResult = await useCase(
      currentLocation: center,
      radiusMeters: 5000,
      vehicle: vehicle,
    );
    final secondResult = await useCase(
      currentLocation: center,
      radiusMeters: 5000,
      vehicle: vehicle,
    );

    expect(firstResult.recommendations, hasLength(1));
    expect(secondResult.recommendations, isEmpty);
    expect(clockCalls, 2);
  });

  test(
    'includes an exact radius boundary and excludes a point just outside',
    () async {
      const distanceCalculator = GeodesicDistanceCalculator();
      const radius = 1000.0;
      final boundaryCoordinate = _coordinateAtMeters(radius);
      final exactDistance = distanceCalculator.distanceMeters(
        center,
        boundaryCoordinate,
      );
      final outside = _station(
        id: 'outside',
        coordinate: _coordinateAtMeters(exactDistance + 1),
        connectors: [
          StationConnector(id: 'outside-connector', type: ConnectorType.type2),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );
      final boundary = _station(
        id: 'boundary',
        coordinate: boundaryCoordinate,
        connectors: [
          StationConnector(id: 'boundary-connector', type: ConnectorType.type2),
        ],
        completeness: ConnectorInformationCompleteness.complete,
      );

      final result = await _useCase(
        [
          ChargingStationSearchResult(stations: [outside, boundary]),
        ],
      )(currentLocation: center, radiusMeters: exactDistance, vehicle: vehicle);

      expect(result.recommendations.map((candidate) => candidate.station.id), [
        'boundary',
      ]);
    },
  );

  test('validates invalid and over-limit radii', () async {
    final useCase = _useCase([ChargingStationSearchResult(stations: [])]);

    for (final radius in [0.0, -1.0, double.nan, double.infinity, 50001.0]) {
      await expectLater(
        useCase(
          currentLocation: center,
          radiusMeters: radius,
          vehicle: vehicle,
        ),
        throwsA(isA<ArgumentError>()),
      );
    }
  });

  test('empty catalog returns valid empty sections', () async {
    final result = await _useCase([ChargingStationSearchResult(stations: [])])(
      currentLocation: center,
      radiusMeters: 5000,
      vehicle: vehicle,
    );

    expect(result.recommendations, isEmpty);
    expect(result.nonRecommendedCandidates, isEmpty);
  });

  test('does not infer an evaluation date when the caller omits it', () async {
    final station = _station(
      id: 'missing-evaluation-time',
      connectors: [
        StationConnector(
          id: 'missing-evaluation-time-connector',
          type: ConnectorType.type2,
        ),
      ],
      completeness: ConnectorInformationCompleteness.complete,
    );
    final result = await EmergencyChargingSearchUseCase(
      _PagedRepository([
        ChargingStationSearchResult(stations: [station]),
      ]),
    )(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

    expect(result.recommendations, isEmpty);
    expect(
      result.nonRecommendedCandidates.single.evidenceIssues,
      contains(
        isA<EmergencyChargingEvidenceIssue>().having(
          (issue) => issue.reason,
          'reason',
          EmergencyChargingEvidenceIssueReason.evaluationTimeMissing,
        ),
      ),
    );
  });

  test(
    'does not turn unknown connector availability into an assertion',
    () async {
      final connector = StationConnector(
        id: 'availability-unknown-connector',
        type: ConnectorType.type2,
      );
      final station = _station(
        id: 'availability-unknown',
        connectors: [connector],
        completeness: ConnectorInformationCompleteness.complete,
      );

      final result = await _useCase([
        ChargingStationSearchResult(stations: [station]),
      ])(currentLocation: center, radiusMeters: 5000, vehicle: vehicle);

      final candidate = result.recommendations.single;
      expect(
        candidate.matchingConnectors.single.availability,
        ConnectorAvailability.unknown,
      );
      expect(candidate.isReliableRecommendation, isTrue);
    },
  );

  test('fails safely if a repository repeats a pagination cursor', () async {
    final repository = _PagedRepository([
      ChargingStationSearchResult(stations: [], nextCursor: 'same'),
      ChargingStationSearchResult(stations: [], nextCursor: 'same'),
    ]);

    await expectLater(
      _search(repository)(
        currentLocation: center,
        radiusMeters: 5000,
        vehicle: vehicle,
      ),
      throwsStateError,
    );
  });
}

EmergencyChargingSearchUseCase _useCase(
  List<ChargingStationSearchResult> pages,
) => _search(_PagedRepository(pages));

VehicleProfile _vehicle() => VehicleProfile(
  brand: 'Fixture',
  model: 'Fixture',
  batteryCapacityKwh: 50,
  averageConsumptionKwhPer100Km: 15,
  connectors: const [ConnectorType.type2],
);

ChargingStation _station({
  required String id,
  double offsetMeters = 100,
  String? address,
  GeoCoordinate? coordinate,
  ChargingStationAccessType access = ChargingStationAccessType.public,
  InfrastructureVerificationStatus infrastructure =
      InfrastructureVerificationStatus.confirmed,
  List<StationConnector>? connectors,
  ConnectorInformationCompleteness completeness =
      ConnectorInformationCompleteness.unknown,
  bool verifyPower = false,
}) {
  final source = StationSourceRecord(
    sourceName: 'Synthetic test fixture',
    importedAt: evaluatedAt,
    lastVerifiedAt: evaluatedAt,
    verificationStatus: StationVerificationStatus.verified,
  );
  final connectorRecords = connectors ?? const <StationConnector>[];
  final evidence = <StationAttributeEvidence>[
    StationAttributeEvidence(
      attribute: StationAttribute.infrastructure,
      sourceRecord: source,
      verificationStatus: StationVerificationStatus.verified,
      verifiedAt: evaluatedAt,
    ),
    if (access != ChargingStationAccessType.unknown)
      StationAttributeEvidence(
        attribute: StationAttribute.access,
        sourceRecord: source,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: evaluatedAt,
      ),
    for (final connector in connectorRecords)
      if (connector.type != null)
        StationAttributeEvidence(
          attribute: StationAttribute.connectorType,
          sourceRecord: source,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: evaluatedAt,
          connectorId: connector.id,
        ),
    if (verifyPower)
      for (final connector in connectorRecords)
        if (connector.maxPowerKw != null)
          StationAttributeEvidence(
            attribute: StationAttribute.connectorPower,
            sourceRecord: source,
            verificationStatus: StationVerificationStatus.verified,
            verifiedAt: evaluatedAt,
            connectorId: connector.id,
          ),
  ];
  return ChargingStation(
    id: id,
    countryCode: 'EC',
    sources: [source],
    coordinates: coordinate ?? _coordinateAtMeters(offsetMeters),
    address: address,
    accessType: access,
    infrastructureVerificationStatus: infrastructure,
    infrastructureVerificationAt:
        infrastructure == InfrastructureVerificationStatus.pending
        ? null
        : evaluatedAt,
    connectorSummaries: connectors,
    connectorInformationCompleteness: completeness,
    attributeEvidence: evidence,
  );
}

GeoCoordinate _coordinateAtMeters(double meters) => GeoCoordinate(
  latitude: 0,
  longitude:
      meters /
      GeodesicDistanceCalculator.earthMeanRadiusMeters *
      180 /
      3.141592653589793,
);

class _PagedRepository implements ChargingStationRepository {
  _PagedRepository(this.pages);

  final List<ChargingStationSearchResult> pages;
  final criteria = <ChargingStationSearchCriteria>[];

  @override
  Future<ChargingStationSearchResult> search(
    ChargingStationSearchCriteria criteria,
  ) async {
    this.criteria.add(criteria);
    if (this.criteria.length > pages.length) {
      throw StateError('Unexpected additional page request.');
    }
    return pages[this.criteria.length - 1];
  }

  @override
  Future<ChargingStation?> findById(String id) async => null;
}

EmergencyChargingSearchUseCase _search(ChargingStationRepository repository) =>
    EmergencyChargingSearchUseCase(
      repository,
      evaluationTimeProvider: () => evaluatedAt,
    );
