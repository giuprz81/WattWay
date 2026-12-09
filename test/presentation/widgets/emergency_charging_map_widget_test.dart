// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:wattway/domain/entities/charging_station.dart';
import 'package:wattway/domain/entities/charging_station_access_type.dart';
import 'package:wattway/domain/entities/connector_compatibility.dart';
import 'package:wattway/domain/entities/emergency_charging_candidate.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';
import 'package:wattway/domain/entities/station_source_record.dart';
import 'package:wattway/presentation/widgets/emergency_charging_map_widget.dart';
import 'package:wattway/presentation/widgets/map_tile_source_config.dart';

void main() {
  testWidgets(
    'uses the search location and omits stations without coordinates',
    (tester) async {
      final currentLocation = GeoCoordinate(
        latitude: -0.1807,
        longitude: -78.4678,
      );
      final candidate = _candidateWithoutCoordinates();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmergencyChargingMapWidget(
              currentLocation: currentLocation,
              recommendations: const [],
              warningCandidates: [candidate],
              selectedStationId: null,
              onStationSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(
        map.options.initialCenter,
        LatLng(currentLocation.latitude, currentLocation.longitude),
      );
      final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(markerLayer.markers, hasLength(1));
      expect(
        find.textContaining('no tiene coordenadas registradas'),
        findsOneWidget,
      );
      expect(find.byType(TileLayer), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'development source identifies WattWay and includes OSM attribution',
    () {
      final source = MapTileSourceConfig.openStreetMapDevelopment;

      expect(
        source.urlTemplate,
        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      );
      expect(source.attributionText, '© OpenStreetMap contributors');
      expect(source.userAgentPackageName, 'com.wattway.wattway_app');
    },
  );

  test('invalid WGS84 coordinates are rejected before they can be mapped', () {
    expect(
      () => GeoCoordinate(latitude: 91, longitude: -78),
      throwsArgumentError,
    );
    expect(
      () => GeoCoordinate(latitude: -0.18, longitude: double.nan),
      throwsArgumentError,
    );
  });
}

EmergencyChargingCandidate _candidateWithoutCoordinates() =>
    EmergencyChargingCandidate(
      station: ChargingStation(
        id: 'map-test-no-coordinate',
        countryCode: 'EC',
        sources: [
          StationSourceRecord(
            sourceName: 'Synthetic widget test fixture',
            importedAt: DateTime.utc(2026),
          ),
        ],
        accessType: ChargingStationAccessType.unknown,
      ),
      distanceMeters: 1200,
      compatibility: ConnectorCompatibility.unknown,
      issues: const [EmergencyChargingCandidateIssue.accessUnknown],
    );
