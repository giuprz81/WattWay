import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/domain/entities/charging_establishment_type.dart';
import 'package:wattway/domain/entities/charging_availability_observation.dart';
import 'package:wattway/domain/entities/charging_point.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/charging_station_search_criteria.dart';
import 'package:wattway/domain/entities/charging_station_search_result.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/infrastructure_verification_status.dart';
import 'package:wattway/domain/entities/station_connector.dart';
import 'package:wattway/domain/entities/station_attribute_evidence.dart';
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
import 'package:wattway/presentation/pages/emergency_charging_page.dart';
import 'package:wattway/presentation/widgets/emergency_charging_map_widget.dart';
import 'package:wattway/presentation/viewmodels/emergency_charging_view_model.dart';

void main() {
  testWidgets('shows the initial state and 10 km default radius', (
    tester,
  ) async {
    final harness = _Harness();
    await _showPage(tester, harness);

    expect(find.text('Cargadores cercanos'), findsOneWidget);
    expect(find.text('Encuentra carga cerca de ti'), findsOneWidget);
    expect(find.text('10 km'), findsOneWidget);
    expect(find.text('Buscar cerca de mí'), findsOneWidget);
  });

  testWidgets('shows loading while obtaining device location', (tester) async {
    final locationCompleter = Completer<GeoCoordinate>();
    final harness = _Harness(locationCompleter: locationCompleter);
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pump();

    expect(find.text('Obteniendo ubicación'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    locationCompleter.complete(_currentLocation);
    await tester.pumpAndSettle();
    expect(find.text('No se encontraron establecimientos'), findsOneWidget);
  });

  testWidgets('shows loading while querying the station catalog', (
    tester,
  ) async {
    final stationCompleter = Completer<ChargingStationSearchResult>();
    final harness = _Harness(stationCompleter: stationCompleter);
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text('Consultando electrolineras'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    stationCompleter.complete(ChargingStationSearchResult(stations: const []));
    await tester.pumpAndSettle();
    expect(find.text('No se encontraron establecimientos'), findsOneWidget);
  });

  testWidgets('shows catalog recommendations and only reported details', (
    tester,
  ) async {
    final harness = _Harness(stations: [_recommendedStation()]);
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();

    expect(find.text('Recomendaciones confiables'), findsOneWidget);
    expect(find.text('Estación de prueba'), findsOneWidget);
    expect(find.text('Centro comercial'), findsOneWidget);
    expect(
      find.text('Conectores compatibles: Tipo 2 (Mennekes)'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Potencia máxima verificada para conectores compatibles: 50 kW',
      ),
      findsOneWidget,
    );
    expect(
      find.text('11 m en línea recta (distancia aproximada)'),
      findsOneWidget,
    );
    expect(
      find.textContaining('disponibilidad operativa no está confirmada'),
      findsOneWidget,
    );
  });

  testWidgets(
    'shows non-recommended candidates in a separate warning section',
    (tester) async {
      final harness = _Harness(stations: [_unverifiedStation()]);
      await _showPage(tester, harness);

      await tester.tap(find.text('Buscar cerca de mí'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lista'));
      await tester.pumpAndSettle();

      expect(find.text('No hay recomendaciones confiables'), findsOneWidget);
      expect(find.text('Establecimientos con advertencias'), findsOneWidget);
      expect(find.text('Requiere revisión'), findsOneWidget);
      expect(
        find.text('Existencia de infraestructura pendiente de verificar'),
        findsOneWidget,
      );
      expect(find.text('Recomendado'), findsNothing);
    },
  );

  testWidgets(
    'keeps recommendations and non-recommended stations in separate sections',
    (tester) async {
      final harness = _Harness(
        stations: [_recommendedStation(), _unverifiedStation()],
      );
      await _showPage(tester, harness);

      await tester.tap(find.text('Buscar cerca de mí'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lista'));
      await tester.pumpAndSettle();

      expect(find.text('Recomendaciones confiables'), findsOneWidget);
      expect(find.text('Establecimientos con advertencias'), findsOneWidget);
      final recommendedCard = find.byKey(
        const ValueKey('emergency-station-widget-test-station'),
      );
      final warningCard = find.byKey(
        const ValueKey('emergency-station-widget-warning-station'),
      );
      expect(recommendedCard, findsOneWidget);
      expect(warningCard, findsOneWidget);
      expect(
        find.descendant(
          of: recommendedCard,
          matching: find.text('Recomendación confiable'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: warningCard,
          matching: find.text('Requiere revisión'),
        ),
        findsOneWidget,
      );
      expect(find.text('Estación de prueba'), findsOneWidget);
      expect(
        find.text('Establecimiento de prueba con advertencia'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'keeps an eligible station recommended when compatible connectors are reported out of service',
    (tester) async {
      final harness = _Harness(stations: [_outOfServiceStation()]);
      await _showPage(tester, harness);

      await tester.tap(find.text('Buscar cerca de mí'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lista'));
      await tester.pumpAndSettle();

      expect(find.text('Recomendaciones confiables'), findsOneWidget);
      expect(find.text('Establecimientos con advertencias'), findsNothing);
      expect(
        find.byKey(
          const ValueKey(
            'emergency-warning-compatibleConnectorsReportedOutOfService',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Todos los conectores compatibles se reportaron fuera de servicio',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('warns when vehicle profile is missing and opens vehicle setup', (
    tester,
  ) async {
    final harness = _Harness(
      vehicleMissing: true,
      stations: [_recommendedStation()],
    );
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();

    expect(find.text('Configura tu vehículo'), findsOneWidget);
    expect(find.text('Configurar vehículo'), findsOneWidget);
    expect(harness.stationsRepository.searchCalls, 0);

    await tester.tap(find.text('Configurar vehículo'));
    await tester.pumpAndSettle();
    expect(find.text('Configuración del vehículo de prueba'), findsOneWidget);
    harness.vehicleRepository.profile = _vehicle;
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(harness.stationsRepository.searchCalls, 1);
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    expect(find.text('Recomendaciones confiables'), findsOneWidget);
  });

  testWidgets('explains denied location permission and offers retry', (
    tester,
  ) async {
    final harness = _Harness(
      locationError: const DeviceLocationException(
        DeviceLocationFailure.permissionDenied,
      ),
    );
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();

    expect(find.text('Permiso de ubicación denegado'), findsOneWidget);
    expect(find.textContaining('permisos del sitio de Chrome'), findsOneWidget);
    expect(find.text('Intentar de nuevo'), findsOneWidget);
    expect(harness.stationsRepository.searchCalls, 0);
  });

  testWidgets('explains a location timeout and offers retry', (tester) async {
    final harness = _Harness(
      locationError: const DeviceLocationException(
        DeviceLocationFailure.timeout,
      ),
    );
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();

    expect(
      harness.viewModel?.status,
      EmergencyChargingStatus.locationUnavailable,
    );
    expect(
      harness.viewModel?.failure,
      EmergencyChargingFailure.locationTimeout,
    );
    expect(find.text('Ubicación no disponible'), findsOneWidget);
    expect(
      find.text(
        'La ubicación tardó demasiado en obtenerse. Vuelve a intentarlo.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Revisa que el servicio de ubicación'),
      findsNothing,
    );
    expect(find.text('Intentar de nuevo'), findsOneWidget);
    expect(harness.vehicleRepository.loadCalls, 0);
    expect(harness.stationsRepository.searchCalls, 0);
  });

  testWidgets('keeps the location service disabled guidance', (tester) async {
    final harness = _Harness(
      locationError: const DeviceLocationException(
        DeviceLocationFailure.serviceUnavailable,
      ),
    );
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();

    expect(find.text('Ubicación no disponible'), findsOneWidget);
    expect(
      find.textContaining('Revisa que el servicio de ubicación'),
      findsOneWidget,
    );
    expect(find.textContaining('tardó demasiado'), findsNothing);
  });

  testWidgets('retries a recoverable catalog error', (tester) async {
    final harness = _Harness(
      failFirstStationSearch: true,
      stations: [_recommendedStation()],
    );
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo consultar el catálogo'), findsOneWidget);
    expect(harness.stationsRepository.searchCalls, 1);

    await tester.tap(find.text('Intentar de nuevo'));
    await tester.pumpAndSettle();
    expect(harness.stationsRepository.searchCalls, 2);
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    expect(find.text('Recomendaciones confiables'), findsOneWidget);
  });

  testWidgets('applies the selected radius to the next search', (tester) async {
    final harness = _Harness();
    await _showPage(tester, harness);

    await tester.tap(find.text('10 km'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25 km').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();

    expect(
      harness.stationsRepository.lastCriteria?.area,
      isA<RadiusSearchArea>(),
    );
    expect(
      (harness.stationsRepository.lastCriteria!.area as RadiusSearchArea)
          .radiusMeters,
      25000,
    );
    expect(find.text('25 km'), findsOneWidget);
  });

  testWidgets(
    'renders the search map without network tiles and keeps list as an alternative',
    (tester) async {
      final harness = _Harness(
        stations: [_recommendedStation(), _unverifiedStation()],
      );
      await _showPage(tester, harness);

      await tester.tap(find.text('Buscar cerca de mí'));
      await tester.pumpAndSettle();

      expect(find.byType(EmergencyChargingMapWidget), findsOneWidget);
      expect(
        find.byKey(const ValueKey('emergency-search-location')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('charging-station-widget-test-station')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('charging-station-widget-warning-station')),
        findsOneWidget,
      );
      expect(find.byType(TileLayer), findsNothing);
      expect(harness.stationsRepository.searchCalls, 1);
      expect(harness.locationRepository.calls, 1);

      await tester.ensureVisible(find.byType(EmergencyChargingMapWidget));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('charging-station-widget-warning-station')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Requiere revisión'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('charging-station-widget-test-station')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Estación de prueba'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('emergency-map-recenter')));
      await tester.pumpAndSettle();
      expect(harness.stationsRepository.searchCalls, 1);
      expect(harness.locationRepository.calls, 1);

      await tester.tap(find.text('Lista'));
      await tester.pumpAndSettle();
      expect(find.byType(EmergencyChargingMapWidget), findsNothing);
      expect(find.text('Recomendaciones confiables'), findsOneWidget);
      expect(find.text('Estación de prueba'), findsOneWidget);
    },
  );

  testWidgets('a new search replaces the previous map markers', (tester) async {
    final harness = _Harness(stations: [_recommendedStation()]);
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('charging-station-widget-test-station')),
      findsOneWidget,
    );

    harness.stationsRepository.stations
      ..clear()
      ..add(_secondRecommendedStation());
    await tester.tap(find.text('Actualizar búsqueda'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('charging-station-widget-test-station')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('charging-station-second-widget-test-station')),
      findsOneWidget,
    );
    expect(harness.stationsRepository.searchCalls, 2);
    expect(harness.locationRepository.calls, 2);
  });

  testWidgets('empty result invites the user to expand the search radius', (
    tester,
  ) async {
    final harness = _Harness();
    await _showPage(tester, harness);

    await tester.tap(find.text('Buscar cerca de mí'));
    await tester.pumpAndSettle();

    expect(find.text('No se encontraron establecimientos'), findsOneWidget);
    expect(find.byType(EmergencyChargingMapWidget), findsNothing);
    expect(find.byType(MarkerLayer), findsNothing);
    expect(
      find.text('Prueba ampliando el radio de búsqueda y vuelve a consultar.'),
      findsOneWidget,
    );
    expect(find.text('Buscar de nuevo'), findsOneWidget);
  });

  testWidgets('keeps the results layout usable on mobile and desktop widths', (
    tester,
  ) async {
    for (final size in [const Size(320, 780), const Size(1280, 900)]) {
      await tester.binding.setSurfaceSize(size);
      final harness = _Harness(stations: [_recommendedStation()]);
      await tester.pumpWidget(
        MaterialApp(
          home: EmergencyChargingPage(
            viewModelFactory: harness.createViewModel,
            vehiclePageBuilder: () => const SizedBox.shrink(),
          ),
        ),
      );
      await tester.tap(find.text('Buscar cerca de mí'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    await tester.binding.setSurfaceSize(null);
  });
}

Future<void> _showPage(
  WidgetTester tester,
  _Harness harness, {
  Size size = const Size(390, 844),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: EmergencyChargingPage(
        viewModelFactory: harness.createViewModel,
        vehiclePageBuilder: () => Scaffold(
          appBar: AppBar(title: const Text('Vehículo de prueba')),
          body: const Center(
            child: Text('Configuración del vehículo de prueba'),
          ),
        ),
      ),
    ),
  );
}

class _Harness {
  _Harness({
    VehicleProfile? vehicleProfile,
    bool vehicleMissing = false,
    this.locationError,
    this.locationCompleter,
    this.stationCompleter,
    this.failFirstStationSearch = false,
    List<ChargingStation> stations = const [],
  }) : vehicleProfile = vehicleMissing ? null : (vehicleProfile ?? _vehicle),
       vehicleRepository = _FakeVehicleProfileRepository(
         vehicleMissing ? null : (vehicleProfile ?? _vehicle),
       ),
       stationsRepository = _FakeChargingStationRepository(
         stations: stations,
         completer: stationCompleter,
         failFirstSearch: failFirstStationSearch,
       ),
       locationRepository = _FakeDeviceLocationRepository(
         error: locationError,
         completer: locationCompleter,
       );

  final VehicleProfile? vehicleProfile;
  final Object? locationError;
  final Completer<GeoCoordinate>? locationCompleter;
  final Completer<ChargingStationSearchResult>? stationCompleter;
  final bool failFirstStationSearch;
  final _FakeVehicleProfileRepository vehicleRepository;
  final _FakeChargingStationRepository stationsRepository;
  final _FakeDeviceLocationRepository locationRepository;
  EmergencyChargingViewModel? viewModel;

  EmergencyChargingViewModel createViewModel() =>
      viewModel = EmergencyChargingViewModel(
        GetCurrentLocationUseCase(locationRepository),
        LoadVehicleProfileUseCase(vehicleRepository),
        EmergencyChargingSearchUseCase(
          stationsRepository,
          compatibilityPolicy: const ConnectorCompatibilityPolicy(),
          priorityPolicy: const EmergencyChargingPriorityPolicy(),
          distanceCalculator: const GeodesicDistanceCalculator(),
          evaluationTimeProvider: () => _evaluationTime,
        ),
      );
}

class _FakeDeviceLocationRepository implements DeviceLocationRepository {
  _FakeDeviceLocationRepository({this.error, this.completer});

  final Object? error;
  final Completer<GeoCoordinate>? completer;
  int calls = 0;

  @override
  Future<GeoCoordinate> getCurrentLocation() {
    calls++;
    if (error != null) return Future<GeoCoordinate>.error(error!);
    return completer?.future ?? Future.value(_currentLocation);
  }
}

class _FakeVehicleProfileRepository implements VehicleProfileRepository {
  _FakeVehicleProfileRepository(this.profile);

  VehicleProfile? profile;
  int loadCalls = 0;

  @override
  Future<VehicleProfile?> load() async {
    loadCalls++;
    return profile;
  }

  @override
  Future<void> save(VehicleProfile profile) async {
    this.profile = profile;
  }
}

class _FakeChargingStationRepository implements ChargingStationRepository {
  _FakeChargingStationRepository({
    required this.stations,
    this.completer,
    required this.failFirstSearch,
  });

  final List<ChargingStation> stations;
  final Completer<ChargingStationSearchResult>? completer;
  final bool failFirstSearch;
  int searchCalls = 0;
  ChargingStationSearchCriteria? lastCriteria;

  @override
  Future<ChargingStationSearchResult> search(
    ChargingStationSearchCriteria criteria,
  ) {
    searchCalls++;
    lastCriteria = criteria;
    if (failFirstSearch && searchCalls == 1) {
      return Future<ChargingStationSearchResult>.error(
        const ChargingStationRepositoryException(
          ChargingStationRepositoryFailure.unavailable,
        ),
      );
    }
    if (completer != null) return completer!.future;
    return Future.value(ChargingStationSearchResult(stations: stations));
  }

  @override
  Future<ChargingStation?> findById(String id) async => null;
}

ChargingStation _recommendedStation() => _verifiedStation(
  id: 'widget-test-station',
  name: 'Estación de prueba',
  pointId: 'widget-point-1',
  connectorId: 'widget-connector-1',
  coordinates: GeoCoordinate(latitude: -0.1808, longitude: -78.4678),
  address: 'Dirección de prueba',
);

ChargingStation _secondRecommendedStation() => _verifiedStation(
  id: 'second-widget-test-station',
  name: 'Segunda estación de prueba',
  pointId: 'second-widget-point-1',
  connectorId: 'second-widget-connector-1',
  coordinates: GeoCoordinate(latitude: -0.1910, longitude: -78.4678),
);

ChargingStation _outOfServiceStation() => _verifiedStation(
  id: 'widget-out-of-service-station',
  name: 'Estación compatible reportada fuera de servicio',
  pointId: 'widget-out-of-service-point',
  connectorId: 'widget-out-of-service-connector',
  coordinates: GeoCoordinate(latitude: -0.1809, longitude: -78.4678),
  availability: ConnectorAvailability.outOfService,
  availabilityObservedAt: _evaluationTime.subtract(const Duration(minutes: 5)),
);

ChargingStation _verifiedStation({
  required String id,
  required String name,
  required String pointId,
  required String connectorId,
  required GeoCoordinate coordinates,
  String? address,
  ConnectorAvailability? availability,
  DateTime? availabilityObservedAt,
}) {
  final source = StationSourceRecord(
    sourceName: 'Widget test fixture; synthetic only',
    importedAt: _verifiedAt,
    lastVerifiedAt: availability == null
        ? _verifiedAt
        : _evaluationTime.subtract(const Duration(minutes: 5)),
    verificationStatus: StationVerificationStatus.verified,
  );
  final connector = StationConnector(
    id: connectorId,
    type: ConnectorType.type2,
    maxPowerKw: 50,
  );
  return ChargingStation(
    id: id,
    name: name,
    countryCode: 'EC',
    establishmentType: ChargingEstablishmentType.shoppingMall,
    accessType: ChargingStationAccessType.public,
    coordinates: coordinates,
    address: address,
    sources: [source],
    chargingPoints: [
      ChargingPoint(id: pointId, connectors: [connector]),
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
          sourceRecord: source,
          verificationStatus: StationVerificationStatus.verified,
          verifiedAt: _verifiedAt,
        ),
      StationAttributeEvidence(
        attribute: StationAttribute.connectorType,
        sourceRecord: source,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: _verifiedAt,
        connectorId: connectorId,
      ),
      StationAttributeEvidence(
        attribute: StationAttribute.connectorPower,
        sourceRecord: source,
        verificationStatus: StationVerificationStatus.verified,
        verifiedAt: _verifiedAt,
        connectorId: connectorId,
      ),
    ],
    availabilityObservations: availability == null
        ? const []
        : [
            ChargingAvailabilityObservation(
              availability: availability,
              observedAt: availabilityObservedAt!,
              sourceRecord: source,
              verificationStatus: StationVerificationStatus.verified,
              connectorId: connectorId,
            ),
          ],
  );
}

ChargingStation _unverifiedStation() => ChargingStation(
  id: 'widget-warning-station',
  name: 'Establecimiento de prueba con advertencia',
  countryCode: 'EC',
  accessType: ChargingStationAccessType.public,
  coordinates: GeoCoordinate(latitude: -0.1838, longitude: -78.4678),
  sources: [
    StationSourceRecord(
      sourceName: 'Widget test fixture; synthetic only',
      importedAt: DateTime.utc(2026),
    ),
  ],
);

final _currentLocation = GeoCoordinate(latitude: -0.1807, longitude: -78.4678);
final _evaluationTime = DateTime.utc(2026, 1, 5, 12);
final _verifiedAt = DateTime.utc(2026, 1, 4, 12);

final _vehicle = VehicleProfile(
  brand: 'Test',
  model: 'EV',
  batteryCapacityKwh: 60,
  averageConsumptionKwhPer100Km: 15,
  connectors: const [ConnectorType.type2],
);
