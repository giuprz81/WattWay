import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/emergency_charging_candidate.dart';
import 'package:wattway/domain/entities/emergency_charging_search_result.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/repositories/charging_station_repository.dart';
import 'package:wattway/domain/repositories/device_location_repository.dart';
import 'package:wattway/domain/repositories/vehicle_profile_repository.dart';
import 'package:wattway/domain/services/connector_compatibility_policy.dart';
import 'package:wattway/domain/services/emergency_charging_priority_policy.dart';
import 'package:wattway/domain/services/geodesic_distance_calculator.dart';
import 'package:wattway/domain/usecases/emergency_charging_search_use_case.dart';
import 'package:wattway/domain/usecases/get_current_location_use_case.dart';
import 'package:wattway/domain/usecases/load_vehicle_profile_use_case.dart';
import 'package:wattway/presentation/viewmodels/emergency_charging_view_model.dart';

void main() {
  test(
    'searches with the device coordinate, saved profile and requested radius',
    () async {
      final harness = _Harness(result: _recommendationsResult());

      await harness.viewModel.searchNearbyStations(radiusMeters: 8000);

      expect(harness.viewModel.status, EmergencyChargingStatus.success);
      expect(harness.viewModel.failure, isNull);
      expect(harness.viewModel.currentLocation, harness.location.coordinate);
      expect(harness.viewModel.vehicleProfile, same(_vehicle));
      expect(harness.viewModel.recommendations, hasLength(1));
      expect(harness.viewModel.candidatesWithWarnings, isEmpty);
      expect(harness.search.calls, 1);
      expect(harness.search.lastLocation, harness.location.coordinate);
      expect(harness.search.lastVehicle, same(_vehicle));
      expect(harness.search.lastRadiusMeters, 8000);
    },
  );

  test(
    'exposes warning candidates without presenting them as recommendations',
    () async {
      final harness = _Harness(result: _warningsOnlyResult());

      await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

      expect(
        harness.viewModel.status,
        EmergencyChargingStatus.noReliableRecommendations,
      );
      expect(harness.viewModel.recommendations, isEmpty);
      expect(harness.viewModel.candidatesWithWarnings, hasLength(1));
      expect(harness.viewModel.failure, isNull);
    },
  );

  test(
    'customer-only recommendation is exposed as requiring a warning',
    () async {
      final harness = _Harness(result: _customerAccessResult());

      await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

      expect(harness.viewModel.status, EmergencyChargingStatus.success);
      expect(harness.viewModel.recommendations, hasLength(1));
      expect(
        harness.viewModel.recommendations.single.requiresCustomerAccess,
        isTrue,
      );
      expect(harness.viewModel.candidatesWithWarnings, hasLength(1));
      expect(
        harness.viewModel.candidatesWithWarnings.single,
        same(harness.viewModel.recommendations.single),
      );
    },
  );

  test('represents a truly empty search as empty, not as an error', () async {
    final harness = _Harness(result: _emptyResult());

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(harness.viewModel.status, EmergencyChargingStatus.empty);
    expect(harness.viewModel.failure, isNull);
    expect(harness.viewModel.recommendations, isEmpty);
    expect(harness.viewModel.candidatesWithWarnings, isEmpty);
  });

  test(
    'permission denial prevents profile loading and station search',
    () async {
      final harness = _Harness(
        locationError: const DeviceLocationException(
          DeviceLocationFailure.permissionDenied,
        ),
      );

      await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

      expect(
        harness.viewModel.status,
        EmergencyChargingStatus.permissionDenied,
      );
      expect(
        harness.viewModel.failure,
        EmergencyChargingFailure.permissionDenied,
      );
      expect(harness.profile.calls, 0);
      expect(harness.search.calls, 0);
    },
  );

  test('unavailable location service prevents the station search', () async {
    final harness = _Harness(
      locationError: const DeviceLocationException(
        DeviceLocationFailure.serviceUnavailable,
      ),
    );

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(
      harness.viewModel.status,
      EmergencyChargingStatus.locationUnavailable,
    );
    expect(
      harness.viewModel.failure,
      EmergencyChargingFailure.locationUnavailable,
    );
    expect(harness.profile.calls, 0);
    expect(harness.search.calls, 0);
  });

  test('location timeout is explicit and does not query the catalog', () async {
    final harness = _Harness(
      locationError: const DeviceLocationException(
        DeviceLocationFailure.timeout,
      ),
    );

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(
      harness.viewModel.status,
      EmergencyChargingStatus.locationUnavailable,
    );
    expect(harness.viewModel.failure, EmergencyChargingFailure.locationTimeout);
    expect(harness.search.calls, 0);
  });

  test('unexpected location errors are surfaced as location errors', () async {
    final harness = _Harness(
      locationError: StateError('internal location error'),
    );

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(harness.viewModel.status, EmergencyChargingStatus.locationError);
    expect(
      harness.viewModel.failure,
      EmergencyChargingFailure.unexpectedLocation,
    );
    expect(harness.profile.calls, 0);
    expect(harness.search.calls, 0);
  });

  test('missing saved vehicle does not execute the station search', () async {
    final harness = _Harness(profileMissing: true);

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(harness.viewModel.status, EmergencyChargingStatus.profileMissing);
    expect(harness.viewModel.vehicleProfile, isNull);
    expect(harness.search.calls, 0);
  });

  test('profile loading failure is distinct from a missing profile', () async {
    final harness = _Harness(profileError: StateError('storage error'));

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(harness.viewModel.status, EmergencyChargingStatus.profileError);
    expect(
      harness.viewModel.failure,
      EmergencyChargingFailure.unexpectedProfileLoad,
    );
    expect(harness.search.calls, 0);
  });

  test(
    'station search errors are surfaced and do not become empty results',
    () async {
      final harness = _Harness(searchError: StateError('catalog failure'));

      await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

      expect(harness.viewModel.status, EmergencyChargingStatus.stationsError);
      expect(
        harness.viewModel.failure,
        EmergencyChargingFailure.unexpectedStationSearch,
      );
      expect(harness.viewModel.result, isNull);
    },
  );

  test('maps semantic station repository failures', () async {
    final harness = _Harness(
      searchError: const ChargingStationRepositoryException(
        ChargingStationRepositoryFailure.timeout,
      ),
    );

    await harness.viewModel.searchNearbyStations(radiusMeters: 5000);

    expect(harness.viewModel.status, EmergencyChargingStatus.stationsError);
    expect(
      harness.viewModel.failure,
      EmergencyChargingFailure.stationRepositoryTimeout,
    );
  });

  test('classifies an invalid radius as invalid search criteria', () async {
    final harness = _Harness(searchError: ArgumentError('radius'));

    await harness.viewModel.searchNearbyStations(radiusMeters: 0);

    expect(harness.viewModel.status, EmergencyChargingStatus.stationsError);
    expect(
      harness.viewModel.failure,
      EmergencyChargingFailure.invalidSearchCriteria,
    );
  });

  test(
    'ignores location completion after dispose and rejects new searches',
    () async {
      final locationCompleter = Completer<GeoCoordinate>();
      final harness = _Harness(locationCompleters: [locationCompleter]);
      var disposed = false;
      var notifications = 0;
      var notificationsAfterDispose = 0;
      harness.viewModel.addListener(() {
        notifications++;
        if (disposed) notificationsAfterDispose++;
      });

      final search = harness.viewModel.searchNearbyStations(radiusMeters: 5000);
      expect(harness.viewModel.status, EmergencyChargingStatus.loadingLocation);
      expect(notifications, 1);

      disposed = true;
      harness.viewModel.dispose();
      locationCompleter.complete(harness.location.coordinate);
      await search;

      expect(harness.viewModel.status, EmergencyChargingStatus.loadingLocation);
      expect(harness.viewModel.currentLocation, isNull);
      expect(harness.viewModel.vehicleProfile, isNull);
      expect(harness.viewModel.result, isNull);
      expect(notifications, 1);
      expect(notificationsAfterDispose, 0);

      await harness.viewModel.searchNearbyStations(radiusMeters: 5000);
      expect(harness.location.calls, 1);
      expect(harness.profile.calls, 0);
      expect(harness.search.calls, 0);
      expect(notificationsAfterDispose, 0);
    },
  );

  test('ignores profile completion after dispose', () async {
    final profileCompleter = Completer<VehicleProfile?>();
    final harness = _Harness(profileCompleters: [profileCompleter]);
    var disposed = false;
    var notifications = 0;
    var notificationsAfterDispose = 0;
    harness.viewModel.addListener(() {
      notifications++;
      if (disposed) notificationsAfterDispose++;
    });

    final search = harness.viewModel.searchNearbyStations(radiusMeters: 5000);
    await _until(() => harness.profile.calls == 1);
    expect(
      harness.viewModel.status,
      EmergencyChargingStatus.loadingVehicleProfile,
    );
    final notificationsAtDispose = notifications;

    disposed = true;
    harness.viewModel.dispose();
    profileCompleter.complete(_vehicle);
    await search;

    expect(
      harness.viewModel.status,
      EmergencyChargingStatus.loadingVehicleProfile,
    );
    expect(harness.viewModel.vehicleProfile, isNull);
    expect(harness.search.calls, 0);
    expect(notifications, notificationsAtDispose);
    expect(notificationsAfterDispose, 0);
  });

  test('ignores station search completion after dispose', () async {
    final searchCompleter = Completer<EmergencyChargingSearchResult>();
    final harness = _Harness(searchCompleters: [searchCompleter]);
    var disposed = false;
    var notifications = 0;
    var notificationsAfterDispose = 0;
    harness.viewModel.addListener(() {
      notifications++;
      if (disposed) notificationsAfterDispose++;
    });

    final search = harness.viewModel.searchNearbyStations(radiusMeters: 5000);
    await _until(() => harness.search.calls == 1);
    expect(harness.viewModel.status, EmergencyChargingStatus.searchingStations);
    final notificationsAtDispose = notifications;

    disposed = true;
    harness.viewModel.dispose();
    searchCompleter.complete(_recommendationsResult());
    await search;

    expect(harness.viewModel.status, EmergencyChargingStatus.searchingStations);
    expect(harness.viewModel.result, isNull);
    expect(notifications, notificationsAtDispose);
    expect(notificationsAfterDispose, 0);
  });

  test(
    'a newer search result cannot be replaced by an older response',
    () async {
      final olderCompleter = Completer<EmergencyChargingSearchResult>();
      final newerCompleter = Completer<EmergencyChargingSearchResult>();
      final harness = _Harness(
        searchCompleters: [olderCompleter, newerCompleter],
      );
      var notifications = 0;
      harness.viewModel.addListener(() => notifications++);

      final olderSearch = harness.viewModel.searchNearbyStations(
        radiusMeters: 5000,
      );
      await _until(() => harness.search.calls == 1);

      final newerSearch = harness.viewModel.searchNearbyStations(
        radiusMeters: 15000,
      );
      await _until(() => harness.search.calls == 2);
      final newerResult = _recommendationsResult();
      newerCompleter.complete(newerResult);
      await newerSearch;

      expect(harness.viewModel.status, EmergencyChargingStatus.success);
      expect(harness.viewModel.result, same(newerResult));
      expect(harness.search.lastRadiusMeters, 15000);
      final notificationsAfterNewerResult = notifications;

      olderCompleter.complete(_emptyResult());
      await olderSearch;

      expect(harness.viewModel.status, EmergencyChargingStatus.success);
      expect(harness.viewModel.result, same(newerResult));
      expect(notifications, notificationsAfterNewerResult);
      harness.viewModel.dispose();
    },
  );
}

Future<void> _until(bool Function() condition) async {
  for (var attempt = 0; attempt < 100 && !condition(); attempt++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(condition(), isTrue);
}

class _Harness {
  _Harness({
    EmergencyChargingSearchResult? result,
    VehicleProfile? profile,
    bool profileMissing = false,
    Object? locationError,
    Object? profileError,
    Object? searchError,
    Completer<EmergencyChargingSearchResult>? searchCompleter,
    List<Completer<GeoCoordinate>> locationCompleters = const [],
    List<Completer<VehicleProfile?>> profileCompleters = const [],
    List<Completer<EmergencyChargingSearchResult>> searchCompleters = const [],
  }) : location = _FakeLocationRepository(
         coordinate: GeoCoordinate(latitude: -0.1807, longitude: -78.4678),
         error: locationError,
         completers: locationCompleters,
       ),
       profile = _FakeVehicleProfileRepository(
         profile: profileMissing ? null : (profile ?? _vehicle),
         error: profileError,
         completers: profileCompleters,
       ),
       search = _FakeEmergencyChargingSearchUseCase(
         result: result ?? _emptyResult(),
         error: searchError,
         completers: searchCompleters.isNotEmpty
             ? searchCompleters
             : (searchCompleter == null ? const [] : [searchCompleter]),
       ) {
    viewModel = EmergencyChargingViewModel(
      GetCurrentLocationUseCase(location),
      LoadVehicleProfileUseCase(this.profile),
      search,
    );
  }

  final _FakeLocationRepository location;
  final _FakeVehicleProfileRepository profile;
  final _FakeEmergencyChargingSearchUseCase search;
  late final EmergencyChargingViewModel viewModel;
}

class _FakeLocationRepository implements DeviceLocationRepository {
  _FakeLocationRepository({
    required this.coordinate,
    this.error,
    this.completers = const [],
  });

  final GeoCoordinate coordinate;
  final Object? error;
  final List<Completer<GeoCoordinate>> completers;
  int calls = 0;

  @override
  Future<GeoCoordinate> getCurrentLocation() {
    calls++;
    final index = calls - 1;
    if (index < completers.length) return completers[index].future;
    if (error != null) return Future<GeoCoordinate>.error(error!);
    return Future<GeoCoordinate>.value(coordinate);
  }
}

class _FakeVehicleProfileRepository implements VehicleProfileRepository {
  _FakeVehicleProfileRepository({
    required this.profile,
    this.error,
    this.completers = const [],
  });

  final VehicleProfile? profile;
  final Object? error;
  final List<Completer<VehicleProfile?>> completers;
  int calls = 0;

  @override
  Future<VehicleProfile?> load() {
    calls++;
    final index = calls - 1;
    if (index < completers.length) return completers[index].future;
    if (error != null) return Future<VehicleProfile?>.error(error!);
    return Future<VehicleProfile?>.value(profile);
  }

  @override
  Future<void> save(VehicleProfile profile) async {}
}

class _FakeEmergencyChargingSearchUseCase
    implements EmergencyChargingSearchUseCase {
  _FakeEmergencyChargingSearchUseCase({
    required this.result,
    this.error,
    this.completers = const [],
  });

  final EmergencyChargingSearchResult result;
  final Object? error;
  final List<Completer<EmergencyChargingSearchResult>> completers;
  int calls = 0;
  GeoCoordinate? lastLocation;
  VehicleProfile? lastVehicle;
  double? lastRadiusMeters;

  @override
  ConnectorCompatibilityPolicy get compatibilityPolicy =>
      const ConnectorCompatibilityPolicy();

  @override
  EmergencyChargingPriorityPolicy get priorityPolicy =>
      const EmergencyChargingPriorityPolicy();

  @override
  GeodesicDistanceCalculator get distanceCalculator =>
      const GeodesicDistanceCalculator();

  @override
  Future<EmergencyChargingSearchResult> call({
    required GeoCoordinate currentLocation,
    required double radiusMeters,
    required VehicleProfile vehicle,
  }) {
    calls++;
    lastLocation = currentLocation;
    lastVehicle = vehicle;
    lastRadiusMeters = radiusMeters;
    final index = calls - 1;
    if (index < completers.length) return completers[index].future;
    if (error != null) {
      return Future<EmergencyChargingSearchResult>.error(error!);
    }
    return Future.value(result);
  }
}

EmergencyChargingSearchResult _emptyResult() => EmergencyChargingSearchResult(
  recommendations: const [],
  nonRecommendedCandidates: const [],
);

EmergencyChargingSearchResult _recommendationsResult() {
  final connector = StationConnector(type: ConnectorType.type2);
  final station = ChargingStation(
    id: 'recommended-fixture',
    countryCode: 'EC',
    coordinates: GeoCoordinate(latitude: -0.18, longitude: -78.46),
    sources: [
      StationSourceRecord(
        sourceName: 'Synthetic unit test fixture',
        importedAt: DateTime.utc(2026),
      ),
    ],
    accessType: ChargingStationAccessType.public,
    infrastructureVerificationStatus:
        InfrastructureVerificationStatus.confirmed,
    infrastructureVerificationAt: DateTime.utc(2026),
  );
  return EmergencyChargingSearchResult(
    recommendations: [
      EmergencyChargingCandidate(
        station: station,
        distanceMeters: 1200,
        compatibility: ConnectorCompatibility.compatible,
        matchingConnectors: [connector],
      ),
    ],
    nonRecommendedCandidates: const [],
  );
}

EmergencyChargingSearchResult _warningsOnlyResult() {
  final station = ChargingStation(
    id: 'warning-fixture',
    countryCode: 'EC',
    sources: [
      StationSourceRecord(
        sourceName: 'Synthetic unit test fixture',
        importedAt: DateTime.utc(2026),
      ),
    ],
    accessType: ChargingStationAccessType.unknown,
  );
  return EmergencyChargingSearchResult(
    recommendations: const [],
    nonRecommendedCandidates: [
      EmergencyChargingCandidate(
        station: station,
        distanceMeters: 2400,
        compatibility: ConnectorCompatibility.unknown,
        issues: const [EmergencyChargingCandidateIssue.accessUnknown],
      ),
    ],
  );
}

EmergencyChargingSearchResult _customerAccessResult() {
  final connector = StationConnector(type: ConnectorType.type2);
  final station = ChargingStation(
    id: 'customer-access-fixture',
    countryCode: 'EC',
    coordinates: GeoCoordinate(latitude: -0.18, longitude: -78.46),
    sources: [
      StationSourceRecord(
        sourceName: 'Synthetic unit test fixture',
        importedAt: DateTime.utc(2026),
      ),
    ],
    accessType: ChargingStationAccessType.customersOnly,
    infrastructureVerificationStatus:
        InfrastructureVerificationStatus.confirmed,
    infrastructureVerificationAt: DateTime.utc(2026),
  );
  return EmergencyChargingSearchResult(
    recommendations: [
      EmergencyChargingCandidate(
        station: station,
        distanceMeters: 1800,
        compatibility: ConnectorCompatibility.compatible,
        matchingConnectors: [connector],
      ),
    ],
    nonRecommendedCandidates: const [],
  );
}

final _vehicle = VehicleProfile(
  brand: 'Test',
  model: 'EV',
  batteryCapacityKwh: 60,
  averageConsumptionKwhPer100Km: 15,
  connectors: const [ConnectorType.type2],
);
