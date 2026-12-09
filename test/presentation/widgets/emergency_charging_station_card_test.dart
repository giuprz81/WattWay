// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_availability_observation.dart';
import 'package:wattway/domain/entities/charging_point.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/emergency_charging_candidate.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_attribute_evidence.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/services/connector_compatibility_policy.dart';
import 'package:wattway/domain/services/emergency_charging_priority_policy.dart';
import 'package:wattway/presentation/widgets/emergency_charging_station_card.dart';

void main() {
  testWidgets('distinguishes public, customers-only, and unknown access', (
    tester,
  ) async {
    await tester.pumpWidget(
      _cards([
        _domainCandidate(
          id: 'public',
          accessType: ChargingStationAccessType.public,
        ),
        _domainCandidate(
          id: 'customers',
          accessType: ChargingStationAccessType.customersOnly,
        ),
        _simpleCandidate(
          id: 'unknown-access',
          accessType: ChargingStationAccessType.unknown,
        ),
      ]),
    );

    expect(find.text('Acceso público'), findsOneWidget);
    expect(find.text('Acceso exclusivo para clientes'), findsOneWidget);
    expect(find.text('Acceso desconocido'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('emergency-warning-customerOnlyAccess')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('emergency-station-unknown-access')),
        matching: find.text('Acceso público'),
      ),
      findsNothing,
    );
  });

  testWidgets('shows only Domain-verified compatible power', (tester) async {
    final verified = _domainCandidate(id: 'verified-power');
    final unverified = _domainCandidate(
      id: 'unverified-power',
      powerEvidenceStatus: StationVerificationStatus.unverified,
      rawPowerKw: 120,
    );
    final missing = _domainCandidate(id: 'missing-power', rawPowerKw: null);

    await tester.pumpWidget(_cards([verified, unverified, missing]));

    final verifiedCard = find.byKey(
      const ValueKey('emergency-station-verified-power'),
    );
    final unverifiedCard = find.byKey(
      const ValueKey('emergency-station-unverified-power'),
    );
    final missingCard = find.byKey(
      const ValueKey('emergency-station-missing-power'),
    );
    expect(
      find.descendant(
        of: verifiedCard,
        matching: find.text(
          'Potencia máxima verificada para conectores compatibles: 50 kW',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: unverifiedCard,
        matching: find.text('Potencia verificada no disponible'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: unverifiedCard, matching: find.text('120 kW')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: missingCard,
        matching: find.text('Potencia verificada no disponible'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows availability state, timestamp, scope and caveat', (
    tester,
  ) async {
    final stationObservation = _domainCandidate(
      id: 'station-observation',
      availability: ConnectorAvailability.available,
      availabilityObservedAt: _evaluationTime.subtract(
        const Duration(minutes: 10),
      ),
      availabilityScope: EmergencyChargingAvailabilityScope.station,
    );
    final connectorObservation = _domainCandidate(
      id: 'connector-observation',
      availability: ConnectorAvailability.occupied,
      availabilityObservedAt: _evaluationTime.subtract(
        const Duration(minutes: 4),
      ),
      availabilityScope:
          EmergencyChargingAvailabilityScope.compatibleConnectors,
    );

    await tester.pumpWidget(_cards([stationObservation, connectorObservation]));

    expect(find.text('Disponible según observación'), findsOneWidget);
    expect(find.text('Alcance: establecimiento'), findsOneWidget);
    expect(find.text('Observado: 05/01/2026 11:50 UTC'), findsOneWidget);
    expect(find.text('Ocupado según observación'), findsOneWidget);
    expect(find.text('Alcance: conectores compatibles'), findsOneWidget);
    expect(find.text('Observado: 05/01/2026 11:56 UTC'), findsOneWidget);
    expect(
      find.textContaining(
        'Es una observación registrada, no una garantía de disponibilidad',
      ),
      findsNWidgets(2),
    );
  });

  testWidgets(
    'shows unknown, stale and disputed evidence safely and de-duplicates warnings',
    (tester) async {
      final staleAvailability = _domainCandidate(
        id: 'stale-availability',
        availability: ConnectorAvailability.available,
        availabilityObservedAt: _evaluationTime.subtract(
          const Duration(minutes: 61),
        ),
      );
      final staleAttribute = _domainCandidate(
        id: 'stale-attribute',
        accessEvidenceAt: _evaluationTime.subtract(const Duration(days: 100)),
      );
      final disputedAttribute = _domainCandidate(
        id: 'disputed-attribute',
        accessEvidenceStatus: StationVerificationStatus.disputed,
      );
      final conflictingAvailability = _conflictingAvailabilityCandidate();
      final duplicateWarning = _simpleCandidate(
        id: 'duplicate-warning',
        warnings: const [
          EmergencyChargingCandidateWarning.availabilityUnconfirmed,
          EmergencyChargingCandidateWarning.availabilityUnconfirmed,
        ],
      );

      await tester.pumpWidget(
        _cards([
          staleAvailability,
          staleAttribute,
          disputedAttribute,
          conflictingAvailability,
          duplicateWarning,
        ]),
      );

      final staleAvailabilityCard = find.byKey(
        const ValueKey('emergency-station-stale-availability'),
      );
      expect(
        find.descendant(
          of: staleAvailabilityCard,
          matching: find.text('Disponibilidad desconocida'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: staleAvailabilityCard,
          matching: find.textContaining(
            'No hay una observación de disponibilidad que Domain pueda presentar',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: staleAvailabilityCard,
          matching: find.byKey(
            const ValueKey('emergency-warning-staleEvidence'),
          ),
        ),
        findsNothing,
        reason: 'Domain does not expose the reason for unknown availability, so Presentation must not label it stale.',
      );
      expect(
        find.byKey(const ValueKey('emergency-warning-staleEvidence')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('emergency-warning-conflictingEvidence')),
        findsOneWidget,
      );
      final conflictingAvailabilityCard = find.byKey(
        const ValueKey('emergency-station-conflicting-availability'),
      );
      expect(
        find.descendant(
          of: conflictingAvailabilityCard,
          matching: find.text('Disponibilidad desconocida'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: conflictingAvailabilityCard,
          matching: find.byKey(
            const ValueKey('emergency-warning-unknownAvailability'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: conflictingAvailabilityCard,
          matching: find.byKey(
            const ValueKey('emergency-warning-conflictingEvidence'),
          ),
        ),
        findsNothing,
        reason: 'Domain returns availability as unknown without exposing a conflict reason.',
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('emergency-station-duplicate-warning')),
          matching: find.byKey(
            const ValueKey('emergency-warning-unknownAvailability'),
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'does not invent missing access, power, address, or availability',
    (tester) async {
      final candidate = _simpleCandidate(
        id: 'unknown-data',
        name: null,
        address: null,
        accessType: ChargingStationAccessType.unknown,
        infrastructureStatus: InfrastructureVerificationStatus.pending,
        verifiedPowerKw: null,
        rawPowerKw: null,
        warnings: const [
          EmergencyChargingCandidateWarning.availabilityUnconfirmed,
        ],
      );

      await tester.pumpWidget(_cards([candidate]));

      expect(find.text('Establecimiento sin nombre'), findsOneWidget);
      expect(find.text('Dirección no registrada'), findsOneWidget);
      expect(find.text('Acceso desconocido'), findsOneWidget);
      expect(find.text('Potencia verificada no disponible'), findsOneWidget);
      expect(find.text('Disponibilidad desconocida'), findsOneWidget);
      expect(find.textContaining('Observado:'), findsNothing);
      expect(find.textContaining('Alcance:'), findsNothing);
      expect(
        find.text('Existencia de infraestructura pendiente de verificar'),
        findsOneWidget,
      );
    },
  );

  testWidgets('adapts without overflow at narrow and wide widths', (
    tester,
  ) async {
    for (final width in [320.0, 1280.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(
        _cards([
          _domainCandidate(
            id: 'responsive',
            accessType: ChargingStationAccessType.customersOnly,
          ),
        ]),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    await tester.binding.setSurfaceSize(null);
  });
}

Widget _cards(List<EmergencyChargingCandidate> candidates) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: Column(
        children: [
          for (final candidate in candidates)
            EmergencyChargingStationCard(candidate: candidate),
        ],
      ),
    ),
  ),
);

EmergencyChargingCandidate _domainCandidate({
  required String id,
  ChargingStationAccessType accessType = ChargingStationAccessType.public,
  StationVerificationStatus accessEvidenceStatus =
      StationVerificationStatus.verified,
  DateTime? accessEvidenceAt,
  StationVerificationStatus powerEvidenceStatus =
      StationVerificationStatus.verified,
  double? rawPowerKw = 50,
  ConnectorAvailability? availability,
  DateTime? availabilityObservedAt,
  EmergencyChargingAvailabilityScope? availabilityScope,
}) {
  final source = StationSourceRecord(
    sourceName: 'Synthetic widget fixture',
    importedAt: _verifiedAt,
    lastVerifiedAt: availability == null
        ? _verifiedAt
        : _evaluationTime.subtract(const Duration(minutes: 5)),
    verificationStatus: StationVerificationStatus.verified,
  );
  final connector = StationConnector(
    id: '$id-connector',
    type: ConnectorType.type2,
    maxPowerKw: rawPowerKw,
  );
  final station = ChargingStation(
    id: id,
    name: id,
    countryCode: 'EC',
    accessType: accessType,
    coordinates: GeoCoordinate(latitude: -0.18, longitude: -78.46),
    sources: [source],
    chargingPoints: [
      ChargingPoint(id: '$id-point', connectors: [connector]),
    ],
    connectorInformationCompleteness: ConnectorInformationCompleteness.complete,
    infrastructureVerificationStatus:
        InfrastructureVerificationStatus.confirmed,
    infrastructureVerificationAt: _verifiedAt,
    attributeEvidence: [
      StationAttributeEvidence(
        attribute: StationAttribute.infrastructure,
        sourceRecord: source,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: _verifiedAt,
      ),
      StationAttributeEvidence(
        attribute: StationAttribute.access,
        sourceRecord: source,
        verificationStatus: accessEvidenceStatus,
        verifiedAt: accessEvidenceAt ?? _verifiedAt,
      ),
      StationAttributeEvidence(
        attribute: StationAttribute.connectorType,
        sourceRecord: source,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: _verifiedAt,
        connectorId: connector.id,
      ),
      if (rawPowerKw != null)
        StationAttributeEvidence(
          attribute: StationAttribute.connectorPower,
          sourceRecord: source,
          verificationStatus: powerEvidenceStatus,
          verifiedAt: _verifiedAt,
          connectorId: connector.id,
        ),
    ],
    availabilityObservations: availability == null
        ? const []
        : [
            ChargingAvailabilityObservation(
              availability: availability,
              observedAt: availabilityObservedAt ?? _evaluationTime,
              sourceRecord: source,
              verificationStatus: StationVerificationStatus.verified,
              connectorId:
                  availabilityScope ==
                      EmergencyChargingAvailabilityScope.station
                  ? null
                  : connector.id,
            ),
          ],
  );
  final compatibility = const ConnectorCompatibilityPolicy()
      .evaluateWithEvidence(vehicle: _vehicle, station: station);
  return const EmergencyChargingPriorityPolicy().classify(
    station: station,
    distanceMeters: 340,
    compatibility: compatibility,
    evaluatedAt: _evaluationTime,
  );
}

EmergencyChargingCandidate _simpleCandidate({
  required String id,
  String? name,
  String? address = 'Dirección de prueba',
  ChargingStationAccessType accessType = ChargingStationAccessType.public,
  InfrastructureVerificationStatus infrastructureStatus =
      InfrastructureVerificationStatus.confirmed,
  double? verifiedPowerKw = 50,
  double? rawPowerKw = 50,
  List<EmergencyChargingCandidateWarning> warnings = const [],
}) {
  final connector = StationConnector(
    id: '$id-connector',
    type: ConnectorType.type2,
    maxPowerKw: rawPowerKw,
  );
  final station = ChargingStation(
    id: id,
    name: name,
    countryCode: 'EC',
    accessType: accessType,
    address: address,
    coordinates: GeoCoordinate(latitude: -0.18, longitude: -78.46),
    sources: [
      StationSourceRecord(
        sourceName: 'Synthetic fixture',
        importedAt: _verifiedAt,
      ),
    ],
    chargingPoints: [
      ChargingPoint(id: '$id-point', connectors: [connector]),
    ],
    connectorInformationCompleteness: ConnectorInformationCompleteness.complete,
    infrastructureVerificationStatus: infrastructureStatus,
    infrastructureVerificationAt:
        infrastructureStatus == InfrastructureVerificationStatus.pending
        ? null
        : _verifiedAt,
  );
  final issues = <EmergencyChargingCandidateIssue>[
    if (accessType == ChargingStationAccessType.unknown)
      EmergencyChargingCandidateIssue.accessUnknown,
    if (infrastructureStatus == InfrastructureVerificationStatus.pending)
      EmergencyChargingCandidateIssue.infrastructurePending,
    if (accessType == ChargingStationAccessType.unknown)
      EmergencyChargingCandidateIssue.compatibilityUnknown,
  ];
  final compatibility = accessType == ChargingStationAccessType.unknown
      ? ConnectorCompatibility.unknown
      : ConnectorCompatibility.compatible;
  return EmergencyChargingCandidate(
    station: station,
    distanceMeters: 340,
    compatibility: compatibility,
    matchingConnectors: compatibility == ConnectorCompatibility.compatible
        ? [connector]
        : const [],
    issues: issues,
    warnings: warnings,
    verifiedMaxCompatiblePowerKw: verifiedPowerKw,
  );
}

EmergencyChargingCandidate _conflictingAvailabilityCandidate() {
  final sourceOne = StationSourceRecord(
    sourceName: 'First synthetic availability source',
    importedAt: _verifiedAt,
    lastVerifiedAt: _evaluationTime.subtract(const Duration(minutes: 5)),
    verificationStatus: StationVerificationStatus.verified,
  );
  final sourceTwo = StationSourceRecord(
    sourceName: 'Second synthetic availability source',
    importedAt: _verifiedAt,
    lastVerifiedAt: _evaluationTime.subtract(const Duration(minutes: 4)),
    verificationStatus: StationVerificationStatus.verified,
  );
  final connector = StationConnector(
    id: 'conflicting-availability-connector',
    type: ConnectorType.type2,
    maxPowerKw: 50,
  );
  final station = ChargingStation(
    id: 'conflicting-availability',
    name: 'Conflicting availability fixture',
    countryCode: 'EC',
    accessType: ChargingStationAccessType.public,
    coordinates: GeoCoordinate(latitude: -0.18, longitude: -78.46),
    sources: [sourceOne, sourceTwo],
    chargingPoints: [
      ChargingPoint(
        id: 'conflicting-availability-point',
        connectors: [connector],
      ),
    ],
    connectorInformationCompleteness: ConnectorInformationCompleteness.complete,
    infrastructureVerificationStatus:
        InfrastructureVerificationStatus.confirmed,
    infrastructureVerificationAt: _verifiedAt,
    attributeEvidence: [
      for (final attribute in [
        StationAttribute.infrastructure,
        StationAttribute.access,
      ])
        StationAttributeEvidence(
          attribute: attribute,
          sourceRecord: sourceOne,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: _verifiedAt,
        ),
      StationAttributeEvidence(
        attribute: StationAttribute.connectorType,
        sourceRecord: sourceOne,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: _verifiedAt,
        connectorId: connector.id,
      ),
      StationAttributeEvidence(
        attribute: StationAttribute.connectorPower,
        sourceRecord: sourceOne,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: _verifiedAt,
        connectorId: connector.id,
      ),
    ],
    availabilityObservations: [
      ChargingAvailabilityObservation(
        availability: ConnectorAvailability.available,
        observedAt: _evaluationTime.subtract(const Duration(minutes: 5)),
        sourceRecord: sourceOne,
        verificationStatus: StationVerificationStatus.verified,
        connectorId: connector.id,
      ),
      ChargingAvailabilityObservation(
        availability: ConnectorAvailability.occupied,
        observedAt: _evaluationTime.subtract(const Duration(minutes: 4)),
        sourceRecord: sourceTwo,
        verificationStatus: StationVerificationStatus.verified,
        connectorId: connector.id,
      ),
    ],
  );
  final compatibility = const ConnectorCompatibilityPolicy()
      .evaluateWithEvidence(vehicle: _vehicle, station: station);
  return const EmergencyChargingPriorityPolicy().classify(
    station: station,
    distanceMeters: 340,
    compatibility: compatibility,
    evaluatedAt: _evaluationTime,
  );
}

final _evaluationTime = DateTime.utc(2026, 1, 5, 12);
final _verifiedAt = DateTime.utc(2026, 1, 4, 12);
final _vehicle = VehicleProfile(
  brand: 'Test',
  model: 'EV',
  batteryCapacityKwh: 60,
  averageConsumptionKwhPer100Km: 15,
  connectors: [ConnectorType.type2],
);
