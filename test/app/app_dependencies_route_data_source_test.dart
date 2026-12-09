import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wattway/app/app_dependencies.dart';
import 'package:wattway/data/datasources/charging_station_asset_data_source.dart';
import 'package:wattway/data/datasources/geolocator_location_data_source.dart';
import 'package:wattway/data/datasources/route_data_source.dart';
import 'package:wattway/data/models/route_plan_request_dto.dart';
import 'package:wattway/data/models/route_plan_response_dto.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/charging_station_search_criteria.dart';
import 'package:wattway/domain/entities/charging_station_search_result.dart';
import 'package:wattway/domain/entities/station_attribute_evidence.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/repositories/charging_station_repository.dart';
import 'package:wattway/domain/repositories/device_location_repository.dart';
import 'package:wattway/domain/repositories/vehicle_profile_repository.dart';

void main() {
  test('selects the HTTP backend when a base URI is configured', () async {
    late http.Request sentRequest;
    final client = MockClient((request) async {
      sentRequest = request;
      return http.Response(
        jsonEncode({
          'requestId': 'req_local',
          'routes': [
            {
              'id': 'option-1',
              'distanceMeters': 12500,
              'durationSeconds': 1200,
            },
          ],
        }),
        200,
      );
    });
    final dependencies = AppDependencies.createDefault(
      backendBaseUri: Uri.parse('http://127.0.0.1:8080'),
      httpClient: client,
      vehicleProfileRepository: _NoopVehicleProfileRepository(),
    );

    final result = await dependencies.planRoutes(
      request: _request,
      vehicleProfile: _profile,
    );

    expect(sentRequest.url, Uri.parse('http://127.0.0.1:8080/api/v1/routes'));
    expect(jsonDecode(sentRequest.body), {
      'origin': {'query': 'Quito'},
      'destination': {'query': 'Cuenca'},
    });
    expect(result.routes.single.route.distanceKm, 12.5);
    client.close();
  });

  test('composition root accepts a controlled route datasource', () async {
    final source = _ControlledRouteDataSource();
    final dependencies = AppDependencies.createDefault(
      routeDataSource: source,
      vehicleProfileRepository: _NoopVehicleProfileRepository(),
    );
    final result = await dependencies.planRoutes(
      request: _request,
      vehicleProfile: _profile,
    );

    expect(source.request?.originQuery, 'Quito');
    expect(source.request?.destinationQuery, 'Cuenca');
    expect(result.routes.single.route.distanceKm, 12.5);
  });

  test('composition root injects the charging-station repository', () async {
    final repository = _ControlledChargingStationRepository();
    final dependencies = AppDependencies.createDefault(
      chargingStationRepository: repository,
      vehicleProfileRepository: _NoopVehicleProfileRepository(),
    );
    final criteria = ChargingStationSearchCriteria(
      area: AdministrativeSearchArea(countryCode: 'EC'),
    );

    final result = await dependencies.searchChargingStations(criteria);
    final station = await dependencies.getChargingStationDetails('fixture-id');

    expect(repository.lastCriteria, same(criteria));
    expect(result.stations, isEmpty);
    expect(repository.lastId, 'fixture-id');
    expect(station, isNull);
  });

  test(
    'composition root builds emergency search with the shared repository',
    () async {
      final evaluatedAt = DateTime.utc(2026, 12, 9, 12);
      final source = StationSourceRecord(
        sourceName: 'Synthetic composition fixture',
        importedAt: evaluatedAt,
        lastVerifiedAt: evaluatedAt,
        verificationStatus: StationVerificationStatus.verified,
      );
      final connector = StationConnector(
        id: 'emergency-fixture-connector',
        type: ConnectorType.type2,
      );
      final station = ChargingStation(
        id: 'emergency-fixture',
        countryCode: 'EC',
        coordinates: GeoCoordinate(latitude: 0, longitude: 0),
        sources: [source],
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
        accessType: ChargingStationAccessType.public,
        infrastructureVerificationStatus:
            InfrastructureVerificationStatus.confirmed,
        infrastructureVerificationAt: evaluatedAt,
        connectorSummaries: [connector],
        connectorInformationCompleteness:
            ConnectorInformationCompleteness.complete,
      );
      final repository = _ControlledChargingStationRepository(
        pages: [
          ChargingStationSearchResult(stations: [station]),
        ],
      );
      final dependencies = AppDependencies.createDefault(
        chargingStationRepository: repository,
        vehicleProfileRepository: _NoopVehicleProfileRepository(),
        evaluationTimeProvider: () => evaluatedAt,
      );

      final result = await dependencies.searchEmergencyChargingStations(
        currentLocation: GeoCoordinate(latitude: 0, longitude: 0),
        radiusMeters: 5000,
        vehicle: _profile,
      );

      expect(result.recommendations.single.station, same(station));
      expect(result.nonRecommendedCandidates, isEmpty);
      expect(repository.lastCriteria?.area, isA<RadiusSearchArea>());
      expect(repository.lastCriteria?.connectorTypes, isEmpty);
      expect(repository.lastCriteria?.accessTypes, isEmpty);
      expect(repository.lastCriteria?.pageSize, 100);
    },
  );

  test(
    'composition samples its injected time provider on each search',
    () async {
      final times = [
        DateTime.utc(2026, 12, 9, 12),
        DateTime.utc(2026, 12, 9, 12, 1),
      ];
      var calls = 0;
      final dependencies = AppDependencies.createDefault(
        chargingStationRepository: _ControlledChargingStationRepository(),
        vehicleProfileRepository: _NoopVehicleProfileRepository(),
        evaluationTimeProvider: () => times[calls++],
      );

      for (var index = 0; index < times.length; index++) {
        await dependencies.searchEmergencyChargingStations(
          currentLocation: GeoCoordinate(latitude: 0, longitude: 0),
          radiusMeters: 1000,
          vehicle: _profile,
        );
      }

      expect(calls, times.length);
    },
  );

  test(
    'composition root accepts a controlled local GeoJSON asset loader',
    () async {
      final dependencies = AppDependencies.createDefault(
        chargingStationAssetDataSource: ChargingStationAssetDataSource(
          assetLoader: (_) async =>
              '{"type":"FeatureCollection","schemaVersion":"1.0.0",'
              '"catalogVersion":"composition-fixture","features":[]}',
        ),
        vehicleProfileRepository: _NoopVehicleProfileRepository(),
      );
      final result = await dependencies.searchChargingStations(
        ChargingStationSearchCriteria(
          area: AdministrativeSearchArea(countryCode: 'EC'),
        ),
      );

      expect(result.stations, isEmpty);
    },
  );

  test(
    'composition root builds the Geolocator repository from a fake source',
    () async {
      final source = GeolocatorLocationDataSource(
        pluginGateway: _ControlledGeolocatorGateway(),
        isWeb: true,
      );
      final dependencies = AppDependencies.createDefault(
        geolocatorLocationDataSource: source,
        vehicleProfileRepository: _NoopVehicleProfileRepository(),
      );

      final location = await dependencies.getCurrentLocation();

      expect(location, GeoCoordinate(latitude: -0.1807, longitude: -78.4678));
    },
  );

  test('composition root accepts a fake location repository', () async {
    final repository = _ControlledDeviceLocationRepository(
      coordinate: GeoCoordinate(latitude: -2.1709, longitude: -79.9224),
    );
    final dependencies = AppDependencies.createDefault(
      deviceLocationRepository: repository,
      vehicleProfileRepository: _NoopVehicleProfileRepository(),
    );

    final location = await dependencies.getCurrentLocation();

    expect(location, repository.coordinate);
    expect(repository.calls, 1);
  });

  test('location use case preserves semantic repository failures', () async {
    final repository = _ControlledDeviceLocationRepository(
      error: const DeviceLocationException(
        DeviceLocationFailure.permissionDenied,
      ),
    );
    final dependencies = AppDependencies.createDefault(
      deviceLocationRepository: repository,
      vehicleProfileRepository: _NoopVehicleProfileRepository(),
    );

    await expectLater(
      dependencies.getCurrentLocation(),
      throwsA(
        isA<DeviceLocationException>().having(
          (exception) => exception.failure,
          'failure',
          DeviceLocationFailure.permissionDenied,
        ),
      ),
    );
  });
}

class _ControlledRouteDataSource implements RouteDataSource {
  RoutePlanRequestDto? request;

  @override
  Future<RoutePlanResponseDto> findRoutes(RoutePlanRequestDto request) async {
    this.request = request;
    return const RoutePlanResponseDto(
      requestId: 'req_test',
      routes: [
        RouteOptionDto(
          id: 'route-test',
          distanceMeters: 12500,
          durationSeconds: 1200,
        ),
      ],
    );
  }
}

class _NoopVehicleProfileRepository implements VehicleProfileRepository {
  @override
  Future<VehicleProfile?> load() async => null;

  @override
  Future<void> save(VehicleProfile profile) async {}
}

class _ControlledDeviceLocationRepository implements DeviceLocationRepository {
  _ControlledDeviceLocationRepository({this.coordinate, this.error});

  final GeoCoordinate? coordinate;
  final DeviceLocationException? error;
  int calls = 0;

  @override
  Future<GeoCoordinate> getCurrentLocation() async {
    calls++;
    if (error case final exception?) throw exception;
    return coordinate!;
  }
}

class _ControlledGeolocatorGateway implements GeolocatorPluginGateway {
  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<DevicePosition> getCurrentPosition({
    required Duration timeLimit,
  }) async => (latitude: -0.1807, longitude: -78.4678);
}

class _ControlledChargingStationRepository
    implements ChargingStationRepository {
  _ControlledChargingStationRepository({this.pages = const []});

  final List<ChargingStationSearchResult> pages;
  var _pageIndex = 0;
  ChargingStationSearchCriteria? lastCriteria;
  String? lastId;

  @override
  Future<ChargingStationSearchResult> search(
    ChargingStationSearchCriteria criteria,
  ) async {
    lastCriteria = criteria;
    if (pages.isNotEmpty) return pages[_pageIndex++];
    return ChargingStationSearchResult(stations: const []);
  }

  @override
  Future<ChargingStation?> findById(String id) async {
    lastId = id;
    return null;
  }
}

const _request = RouteRequest(
  origin: RouteLocation('Quito'),
  destination: RouteLocation('Cuenca'),
  initialBatteryPercent: 80,
  minimumArrivalBatteryPercent: 15,
);

final _profile = VehicleProfile(
  brand: 'Test',
  model: 'EV',
  batteryCapacityKwh: 60,
  averageConsumptionKwhPer100Km: 15,
  connectors: const [ConnectorType.type2],
);
