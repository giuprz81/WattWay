import 'package:flutter/services.dart';

typedef ChargingStationAssetLoader = Future<String> Function(String assetPath);

enum ChargingStationAssetFailure { readFailure }

class ChargingStationAssetDataSourceException implements Exception {
  const ChargingStationAssetDataSourceException(
    this.failure, {
    required this.cause,
    required this.stackTrace,
  });

  final ChargingStationAssetFailure failure;
  final Object cause;
  final StackTrace stackTrace;
}

/// Reads the versioned local GeoJSON asset. The loader is injectable in tests.
class ChargingStationAssetDataSource {
  ChargingStationAssetDataSource({ChargingStationAssetLoader? assetLoader})
    : _assetLoader = assetLoader ?? _loadFromBundle;

  static const assetPath = 'assets/data/charging_stations.geojson';

  final ChargingStationAssetLoader _assetLoader;

  Future<String> loadCatalog() async {
    try {
      return await _assetLoader(assetPath);
    } catch (error, stackTrace) {
      throw ChargingStationAssetDataSourceException(
        ChargingStationAssetFailure.readFailure,
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<String> _loadFromBundle(String path) =>
      rootBundle.loadString(path);
}
