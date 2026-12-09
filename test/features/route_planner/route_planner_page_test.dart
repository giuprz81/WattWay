import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wattway/data/datasources/http_route_data_source.dart';
import 'package:wattway/data/datasources/vehicle_profile_storage.dart';
import 'package:wattway/data/models/vehicle_profile_model.dart';
import 'package:wattway/data/repositories/backend_route_repository.dart';
import 'package:wattway/data/repositories/shared_preferences_vehicle_profile_repository.dart';
import 'package:wattway/data/repositories/unconfigured_route_repository.dart';
import 'package:wattway/domain/entities/route_option.dart';
import 'package:wattway/domain/entities/route_request.dart';
import 'package:wattway/domain/entities/vehicle_profile.dart';
import 'package:wattway/domain/entities/connector_type.dart';
import 'package:wattway/domain/repositories/route_repository.dart';
import 'package:wattway/domain/usecases/load_vehicle_profile_use_case.dart';
import 'package:wattway/domain/usecases/plan_routes_use_case.dart';
import 'package:wattway/domain/usecases/save_vehicle_profile_use_case.dart';
import 'package:wattway/presentation/viewmodels/route_planner_view_model.dart';
import 'package:wattway/presentation/pages/route_planner_page.dart';
import 'package:wattway/presentation/pages/vehicle_page.dart';

void main() {
  testWidgets('informa que falta registrar un vehículo', (tester) async {
    await tester.pumpWidget(MaterialApp(home: _buildRoutePlannerPage()));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Aún no hay un vehículo guardado.'),
      findsOneWidget,
    );
    expect(find.text('Registrar vehículo'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('route-search')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('muestra una ruta recibida y advierte energía insuficiente', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view
      ..physicalSize = const Size(360, 1000)
      ..devicePixelRatio = 1;

    final repository = _OneRouteRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: _buildRoutePlannerPage(
          profile: _sampleProfile(),
          routeRepository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('route-origin')), 'Quito');
    await tester.enterText(
      find.byKey(const ValueKey('route-destination')),
      'Cuenca',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();

    expect(repository.lastRequest?.origin.query, 'Quito');
    expect(repository.lastRequest?.destination.query, 'Cuenca');
    expect(repository.lastRequest?.initialBatteryPercent, 80);
    expect(repository.lastRequest?.minimumArrivalBatteryPercent, 15);
    expect(find.byKey(const ValueKey('route-option-0')), findsOneWidget);
    expect(find.text('Opción 2'), findsNothing);
    expect(find.textContaining('no es viable'), findsOneWidget);
    expect(find.textContaining('17,5 kWh'), findsOneWidget);
    expect(
      find.textContaining('conservando la reserva mínima de 15 %'),
      findsOneWidget,
    );
    expect(find.text('No alcanzaría el destino'), findsOneWidget);
    expect(find.text('0,0 %'), findsNothing);
    expect(find.textContaining('Energía estimada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra batería estimada si llega bajo la reserva', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _buildRoutePlannerPage(
          profile: _sampleProfile(),
          routeRepository: _OneRouteRepository(distanceKm: 170),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('route-origin')), 'Quito');
    await tester.enterText(
      find.byKey(const ValueKey('route-destination')),
      'Cuenca',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();

    expect(find.text('12,0 %'), findsOneWidget);
    expect(find.text('No alcanzaría el destino'), findsNothing);
    expect(
      find.textContaining('queda por debajo de la reserva de 15 %'),
      findsOneWidget,
    );
  });

  testWidgets('muestra batería estimada cuando conserva la reserva', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _buildRoutePlannerPage(
          profile: _sampleProfile(),
          routeRepository: _OneRouteRepository(distanceKm: 150),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('route-origin')), 'Quito');
    await tester.enterText(
      find.byKey(const ValueKey('route-destination')),
      'Cuenca',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();

    expect(find.text('20,0 %'), findsOneWidget);
    expect(find.text('No alcanzaría el destino'), findsNothing);
    expect(
      find.text('La estimación alcanza la reserva mínima configurada.'),
      findsOneWidget,
    );
  });

  testWidgets('explica que falta configurar el backend de rutas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _buildRoutePlannerPage(
          profile: _sampleProfile(),
          routeRepository: const UnconfiguredRouteRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('route-origin')), 'Quito');
    await tester.enterText(
      find.byKey(const ValueKey('route-destination')),
      'Guayaquil',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('El servicio de rutas no está configurado'),
      findsOneWidget,
    );
    expect(find.text('Opciones recibidas'), findsNothing);
  });

  testWidgets('muestra un mensaje seguro para el 503 del backend', (
    tester,
  ) async {
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'requestId': 'req_test',
          'error': {
            'code': 'ROUTE_SERVICE_UNAVAILABLE',
            'message': 'Sensitive upstream credential detail',
            'retryable': true,
          },
        }),
        503,
        headers: const {'content-type': 'application/json'},
      );
    });
    final repository = BackendRouteRepository(
      HttpRouteDataSource(
        baseUri: Uri.parse('http://127.0.0.1:8080'),
        client: client,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: _buildRoutePlannerPage(
          profile: _sampleProfile(),
          routeRepository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('route-origin')), 'Quito');
    await tester.enterText(
      find.byKey(const ValueKey('route-destination')),
      'Cuenca',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining(
        'El servicio de rutas no está disponible temporalmente',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Sensitive upstream credential detail'),
      findsNothing,
    );
    expect(find.text('Opciones recibidas'), findsNothing);
    client.close();
  });

  testWidgets('muestra un estado vacío cuando no se reciben rutas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: _buildRoutePlannerPage(
          profile: _sampleProfile(),
          routeRepository: _EmptyRouteRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('route-origin')), 'Quito');
    await tester.enterText(
      find.byKey(const ValueKey('route-destination')),
      'Cuenca',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('route-search')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('El servicio no devolvió rutas'),
      findsOneWidget,
    );
    expect(find.text('Opciones recibidas'), findsNothing);
  });

  testWidgets('mantiene el formulario sin desbordamientos en varios anchos', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final width in [150.0, 360.0, 1280.0]) {
      tester.view
        ..physicalSize = Size(width, 1000)
        ..devicePixelRatio = 1;

      await tester.pumpWidget(
        MaterialApp(home: _buildRoutePlannerPage(profile: _sampleProfile())),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('route-initial-battery')),
      );
      await tester.pumpAndSettle();

      tester
          .widget<Slider>(find.byKey(const ValueKey('route-initial-battery')))
          .onChanged!(100);
      tester
          .widget<Slider>(find.byKey(const ValueKey('route-arrival-reserve')))
          .onChanged!(10);
      await tester.pumpAndSettle();

      expect(find.text('Batería al iniciar'), findsOneWidget);
      expect(find.text('Reserva mínima al llegar'), findsOneWidget);
      expect(find.text('100 %'), findsOneWidget);
      expect(find.text('10 %'), findsOneWidget);
      expect(find.byKey(const ValueKey('route-search')), findsOneWidget);
      if (width == 150) {
        expect(
          tester
              .getSize(
                find.byKey(const ValueKey('route-initial-battery-header')),
              )
              .width,
          closeTo(74, 0.1),
        );
        expect(
          tester.getRect(find.text('100 %')).top,
          greaterThan(tester.getRect(find.text('Batería al iniciar')).bottom),
        );
        expect(
          tester.getRect(find.text('10 %')).top,
          greaterThan(
            tester.getRect(find.text('Reserva mínima al llegar')).bottom,
          ),
        );
      } else {
        for (final (title, percentage, key) in [
          (
            'Batería al iniciar',
            '100 %',
            const ValueKey('route-initial-battery-header'),
          ),
          (
            'Reserva mínima al llegar',
            '10 %',
            const ValueKey('route-arrival-reserve-header'),
          ),
        ]) {
          final headerRect = tester.getRect(find.byKey(key));
          final labelRect = tester.getRect(find.text(title));
          final percentageRect = tester.getRect(find.text(percentage));

          expect(
            percentageRect.top,
            closeTo(labelRect.top, 0.1),
            reason:
                'Viewport $width, encabezado $key: $headerRect; etiqueta: '
                '$labelRect; porcentaje: $percentageRect.',
          );
          expect(
            percentageRect.right,
            closeTo(headerRect.right, 0.1),
            reason:
                'Viewport $width, encabezado $key: $headerRect; porcentaje: '
                '$percentageRect.',
          );
          expect(labelRect.left, closeTo(headerRect.left, 0.1));
          expect(
            percentageRect.left - labelRect.right,
            closeTo(16, 0.1),
            reason: 'Debe quedar espacio entre "$title" y "$percentage".',
          );
        }
      }

      final renderingErrors = <Object>[];
      while (true) {
        final renderingError = tester.takeException();
        if (renderingError == null) break;
        renderingErrors.add(renderingError);
      }
      expect(
        renderingErrors,
        isEmpty,
        reason: 'El formulario desbordó con ancho de $width px.',
      );
    }
  });

  testWidgets(
    'descarta una consulta al editar el formulario y no acepta su respuesta tardía',
    (tester) async {
      final repository = _DeferredRouteRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: _buildRoutePlannerPage(
            profile: _sampleProfile(),
            routeRepository: repository,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('route-origin')),
        'Quito',
      );
      await tester.enterText(
        find.byKey(const ValueKey('route-destination')),
        'Cuenca',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('route-search')));
      await tester.pump();
      expect(repository.calls, hasLength(1));
      expect(repository.calls[0].request.origin.query, 'Quito');

      await tester.enterText(
        find.byKey(const ValueKey('route-origin')),
        'Loja',
      );
      await tester.enterText(
        find.byKey(const ValueKey('route-destination')),
        'Ambato',
      );
      expect(
        find.textContaining(
          'La consulta se descartó porque cambiaste sus datos',
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('route-search')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('route-search')));
      await tester.pump();
      expect(repository.calls, hasLength(2));
      expect(repository.calls[1].request.origin.query, 'Loja');
      expect(repository.calls[1].request.destination.query, 'Ambato');

      repository.calls[1].completer.complete([
        const RouteOption(
          id: 'newer',
          distanceKm: 200,
          duration: Duration(hours: 3),
        ),
      ]);
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('Loja → Ambato'));
      await tester.pumpAndSettle();
      expect(find.textContaining('200,0 km'), findsOneWidget);
      expect(find.textContaining('Loja → Ambato'), findsOneWidget);

      repository.calls[0].completer.complete([
        const RouteOption(
          id: 'older',
          distanceKm: 50,
          duration: Duration(hours: 1),
        ),
      ]);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.textContaining('200,0 km'), findsOneWidget);
      expect(find.textContaining('50,0 km'), findsNothing);
      expect(find.textContaining('Loja → Ambato'), findsOneWidget);
    },
  );
}

RoutePlannerPage _buildRoutePlannerPage({
  VehicleProfile? profile,
  RouteRepository? routeRepository,
}) {
  final vehicleRepository = SharedPreferencesVehicleProfileRepository(
    storage: _MemoryVehicleProfileStorage(profile: profile),
  );
  final loadProfile = LoadVehicleProfileUseCase(vehicleRepository);
  final saveProfile = SaveVehicleProfileUseCase(vehicleRepository);
  return RoutePlannerPage(
    viewModelFactory: () => RoutePlannerViewModel(
      loadProfile,
      PlanRoutesUseCase(routeRepository ?? const UnconfiguredRouteRepository()),
    ),
    vehiclePageBuilder: () => VehiclePage(
      loadVehicleProfile: loadProfile,
      saveVehicleProfile: saveProfile,
    ),
  );
}

VehicleProfile _sampleProfile() => VehicleProfile(
  brand: 'Marca',
  model: 'Modelo',
  batteryCapacityKwh: 50,
  averageConsumptionKwhPer100Km: 20,
  connectors: const [ConnectorType.type2],
);

class _MemoryVehicleProfileStorage implements VehicleProfileStorage {
  _MemoryVehicleProfileStorage({VehicleProfile? profile}) {
    if (profile != null) {
      _storedProfile = jsonEncode(
        VehicleProfileModel.fromEntity(profile).toJson(),
      );
    }
  }

  String? _storedProfile;

  @override
  Future<String?> readProfile() async => _storedProfile;

  @override
  Future<void> writeProfile(String value) async {
    _storedProfile = value;
  }
}

class _OneRouteRepository implements RouteRepository {
  _OneRouteRepository({this.distanceKm = 250});

  final double distanceKm;
  RouteRequest? lastRequest;

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async {
    lastRequest = request;
    return [
      RouteOption(
        id: 'provider-route-1',
        distanceKm: distanceKm,
        duration: Duration(hours: 4),
      ),
    ];
  }
}

class _EmptyRouteRepository implements RouteRepository {
  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) async => [];
}

class _DeferredRouteRepository implements RouteRepository {
  final calls = <_PendingRouteCall>[];

  @override
  Future<List<RouteOption>> findRoutes(RouteRequest request) {
    final call = _PendingRouteCall(request);
    calls.add(call);
    return call.completer.future;
  }
}

class _PendingRouteCall {
  _PendingRouteCall(this.request);

  final RouteRequest request;
  final completer = Completer<List<RouteOption>>();
}
