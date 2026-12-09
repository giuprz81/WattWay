import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/datasources/charging_station_asset_data_source.dart';
import 'package:wattway/data/models/charging_station_catalog_model.dart';

import '../support/charging_station_geojson_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads GeoJSON asynchronously from the injected asset reader', () async {
    var requestedPath = '';
    final source = ChargingStationAssetDataSource(
      assetLoader: (path) async {
        requestedPath = path;
        return chargingStationCatalog(const []);
      },
    );

    final value = await source.loadCatalog();

    expect(requestedPath, ChargingStationAssetDataSource.assetPath);
    expect(value, contains('FeatureCollection'));
  });

  test(
    'registered production asset is valid and intentionally empty',
    () async {
      final source = ChargingStationAssetDataSource();
      final catalog = ChargingStationCatalogModel.decode(
        await source.loadCatalog(),
      );

      expect(catalog.schemaVersion, '1.0.0');
      expect(catalog.catalogVersion, '0.1.0');
      expect(catalog.features, isEmpty);
    },
  );

  test('wraps asset read failures without leaking platform details', () async {
    final source = ChargingStationAssetDataSource(
      assetLoader: (_) async => throw StateError('fixture failure detail'),
    );

    await expectLater(
      source.loadCatalog(),
      throwsA(
        isA<ChargingStationAssetDataSourceException>().having(
          (error) => error.failure,
          'failure',
          ChargingStationAssetFailure.readFailure,
        ),
      ),
    );
  });
}
