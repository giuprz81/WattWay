import '../entities/charging_station_search_criteria.dart';
import '../entities/charging_station.dart';
import '../entities/charging_availability_observation.dart';
import '../entities/charging_point.dart';
import '../entities/emergency_charging_candidate.dart';
import '../entities/emergency_charging_search_result.dart';
import '../entities/geo_coordinate.dart';
import '../entities/station_attribute_evidence.dart';
import '../entities/station_connector.dart';
import '../entities/station_source_record.dart';
import '../entities/vehicle_profile.dart';
import '../repositories/charging_station_repository.dart';
import '../services/connector_compatibility_policy.dart';
import '../services/emergency_charging_priority_policy.dart';
import '../services/geodesic_distance_calculator.dart';

/// Searches the complete local radius result and applies emergency policies.
class EmergencyChargingSearchUseCase {
  const EmergencyChargingSearchUseCase(
    this._repository, {
    this.compatibilityPolicy = const ConnectorCompatibilityPolicy(),
    this.priorityPolicy = const EmergencyChargingPriorityPolicy(),
    this.distanceCalculator = const GeodesicDistanceCalculator(),
    DateTime Function()? evaluationTimeProvider,
  }) : _evaluationTimeProvider = evaluationTimeProvider;

  static const double maximumRadiusMeters = 50000;
  static const int _pageSize = 100;

  final ChargingStationRepository _repository;
  final ConnectorCompatibilityPolicy compatibilityPolicy;
  final EmergencyChargingPriorityPolicy priorityPolicy;
  final GeodesicDistanceCalculator distanceCalculator;

  /// Supplies one explicit reference instant per search. If omitted, Domain
  /// fails closed rather than reading a system clock.
  final DateTime Function()? _evaluationTimeProvider;

  Future<EmergencyChargingSearchResult> call({
    required GeoCoordinate currentLocation,
    required double radiusMeters,
    required VehicleProfile vehicle,
  }) async {
    final evaluatedAt = _evaluationTimeProvider?.call();
    if (!radiusMeters.isFinite ||
        radiusMeters <= 0 ||
        radiusMeters > maximumRadiusMeters) {
      throw ArgumentError.value(
        radiusMeters,
        'radiusMeters',
        'Must be finite, positive, and no greater than '
            '$maximumRadiusMeters metres.',
      );
    }

    final area = RadiusSearchArea(
      center: currentLocation,
      radiusMeters: radiusMeters,
    );
    final stationsById = <String, ChargingStation>{};
    final requestedCursors = <String?>{};
    String? cursor;

    while (true) {
      if (!requestedCursors.add(cursor)) {
        throw StateError('Charging station repository repeated a cursor.');
      }
      final page = await _repository.search(
        ChargingStationSearchCriteria(
          area: area,
          pageSize: _pageSize,
          cursor: cursor,
        ),
      );
      for (final station in page.stations) {
        final existing = stationsById[station.id];
        if (existing == null) {
          stationsById[station.id] = station;
        } else if (!_sameStationRecord(existing, station)) {
          throw EmergencyChargingSearchException(
            EmergencyChargingSearchFailure.conflictingStationId,
            stationId: station.id,
          );
        }
      }
      cursor = page.nextCursor;
      if (cursor == null) break;
    }

    final candidates = <EmergencyChargingCandidate>[];
    for (final station in stationsById.values) {
      final coordinate = station.coordinates;
      if (coordinate == null) continue;
      final distanceMeters = distanceCalculator.distanceMeters(
        currentLocation,
        coordinate,
      );
      // Enforce the requested boundary even if another repository
      // implementation returns a broader set than the criteria describes.
      if (distanceMeters > radiusMeters) continue;

      final compatibility = compatibilityPolicy.evaluateWithEvidence(
        vehicle: vehicle,
        station: station,
      );
      candidates.add(
        priorityPolicy.classify(
          station: station,
          distanceMeters: distanceMeters,
          compatibility: compatibility,
          evaluatedAt: evaluatedAt,
        ),
      );
    }
    return priorityPolicy.order(candidates);
  }
}

enum EmergencyChargingSearchFailure { conflictingStationId }

/// Semantic failure raised when paginated sources return conflicting station
/// records under the same stable station ID.
class EmergencyChargingSearchException implements Exception {
  const EmergencyChargingSearchException(this.failure, {this.stationId});

  final EmergencyChargingSearchFailure failure;
  final String? stationId;
}

bool _sameStationRecord(ChargingStation first, ChargingStation second) {
  if (first.id != second.id ||
      first.name != second.name ||
      first.establishmentType != second.establishmentType ||
      first.accessType != second.accessType ||
      first.operatorName != second.operatorName ||
      first.address != second.address ||
      first.city != second.city ||
      first.province != second.province ||
      first.countryCode != second.countryCode ||
      !_sameCoordinate(first.coordinates, second.coordinates) ||
      first.openingHours != second.openingHours ||
      first.accessConditions != second.accessConditions ||
      first.additionalDetails != second.additionalDetails ||
      first.connectorInformationCompleteness !=
          second.connectorInformationCompleteness ||
      first.verificationStatus != second.verificationStatus ||
      first.lastVerifiedAt != second.lastVerifiedAt ||
      first.infrastructureVerificationStatus !=
          second.infrastructureVerificationStatus ||
      first.infrastructureVerificationAt !=
          second.infrastructureVerificationAt) {
    return false;
  }
  return _sameUnorderedList(first.sources, second.sources, _sameSource) &&
      _sameOptionalUnorderedList(
        first.chargingPoints,
        second.chargingPoints,
        _samePoint,
      ) &&
      _sameOptionalUnorderedList(
        first.connectorSummaries,
        second.connectorSummaries,
        _sameConnector,
      ) &&
      _sameUnorderedList(
        first.attributeEvidence,
        second.attributeEvidence,
        _sameEvidence,
      ) &&
      _sameUnorderedList(
        first.availabilityObservations,
        second.availabilityObservations,
        _sameAvailabilityObservation,
      );
}

bool _sameCoordinate(GeoCoordinate? first, GeoCoordinate? second) =>
    first?.latitude == second?.latitude &&
    first?.longitude == second?.longitude;

bool _sameOptionalUnorderedList<T>(
  List<T>? first,
  List<T>? second,
  bool Function(T, T) equals,
) {
  if (first == null || second == null) return first == null && second == null;
  return _sameUnorderedList(first, second, equals);
}

bool _sameUnorderedList<T>(
  List<T> first,
  List<T> second,
  bool Function(T, T) equals,
) {
  if (first.length != second.length) return false;
  final unmatched = [...second];
  for (final item in first) {
    final matchIndex = unmatched.indexWhere(
      (candidate) => equals(item, candidate),
    );
    if (matchIndex < 0) return false;
    unmatched.removeAt(matchIndex);
  }
  return unmatched.isEmpty;
}

bool _sameSource(StationSourceRecord first, StationSourceRecord second) =>
    first.sourceName == second.sourceName &&
    first.externalId == second.externalId &&
    first.url == second.url &&
    first.licenseReference == second.licenseReference &&
    first.sourceUpdatedAt == second.sourceUpdatedAt &&
    first.importedAt == second.importedAt &&
    first.lastVerifiedAt == second.lastVerifiedAt &&
    first.verificationStatus == second.verificationStatus;

bool _sameConnector(StationConnector first, StationConnector second) =>
    first.id == second.id &&
    first.type == second.type &&
    first.sourceTypeLabel == second.sourceTypeLabel &&
    first.maxPowerKw == second.maxPowerKw &&
    first.quantity == second.quantity &&
    first.availability == second.availability &&
    first.availabilityObservedAt == second.availabilityObservedAt;

bool _samePoint(ChargingPoint first, ChargingPoint second) =>
    first.id == second.id &&
    first.sourceId == second.sourceId &&
    first.availability == second.availability &&
    first.availabilityObservedAt == second.availabilityObservedAt &&
    _sameOptionalUnorderedList(
      first.connectors,
      second.connectors,
      _sameConnector,
    );

bool _sameEvidence(
  StationAttributeEvidence first,
  StationAttributeEvidence second,
) =>
    first.attribute == second.attribute &&
    first.connectorId == second.connectorId &&
    first.verificationStatus == second.verificationStatus &&
    first.verifiedAt == second.verifiedAt &&
    _sameSource(first.sourceRecord, second.sourceRecord);

bool _sameAvailabilityObservation(
  ChargingAvailabilityObservation first,
  ChargingAvailabilityObservation second,
) =>
    first.availability == second.availability &&
    first.observedAt == second.observedAt &&
    first.verificationStatus == second.verificationStatus &&
    first.connectorId == second.connectorId &&
    _sameSource(first.sourceRecord, second.sourceRecord);
