import 'package:flutter/foundation.dart' show kDebugMode;

/// Public tile-server settings kept outside map widgets.
class MapTileSourceConfig {
  const MapTileSourceConfig({
    required this.urlTemplate,
    required this.attributionText,
    required this.userAgentPackageName,
  }) : assert(urlTemplate != ''),
       assert(attributionText != ''),
       assert(userAgentPackageName != '');

  /// Development tiles from OSM's public server. Do not use as a production
  /// service: it has no availability guarantee and its tile policy applies.
  static const openStreetMapDevelopment = MapTileSourceConfig(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    attributionText: '© OpenStreetMap contributors',
    userAgentPackageName: 'com.wattway.wattway_app',
  );

  final String urlTemplate;
  final String attributionText;

  /// Used by flutter_map on native platforms. Browsers control the Web UA.
  final String userAgentPackageName;

  /// Reads a public tile source from compile-time configuration.
  ///
  /// A debug build defaults to OSM's standard tiles for local development.
  /// Release builds require an explicitly configured provider and attribution.
  /// No tile key or secret belongs in this client configuration.
  static MapTileSourceConfig? fromEnvironment() {
    const urlTemplate = String.fromEnvironment('WATTWAY_MAP_TILE_URL');
    const attributionText = String.fromEnvironment(
      'WATTWAY_MAP_TILE_ATTRIBUTION',
    );
    const userAgentPackageName = String.fromEnvironment(
      'WATTWAY_MAP_TILE_USER_AGENT',
      defaultValue: 'com.wattway.wattway_app',
    );

    if (urlTemplate.isEmpty) {
      return kDebugMode ? openStreetMapDevelopment : null;
    }
    if (attributionText.trim().isEmpty) {
      throw StateError(
        'WATTWAY_MAP_TILE_ATTRIBUTION is required when a tile URL is set.',
      );
    }
    return MapTileSourceConfig(
      urlTemplate: urlTemplate,
      attributionText: attributionText,
      userAgentPackageName: userAgentPackageName,
    );
  }
}
