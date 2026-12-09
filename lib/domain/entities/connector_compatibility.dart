import 'station_connector.dart';

enum ConnectorCompatibility { compatible, incompatible, unknown }

/// Connector evidence that supports a compatibility assessment.
class ConnectorCompatibilityEvaluation {
  ConnectorCompatibilityEvaluation({
    required this.compatibility,
    List<StationConnector> matchingConnectors = const [],
  }) : matchingConnectors = List<StationConnector>.unmodifiable(
         matchingConnectors,
       ) {
    if (compatibility == ConnectorCompatibility.compatible &&
        this.matchingConnectors.isEmpty) {
      throw ArgumentError(
        'A compatible result requires at least one matching connector.',
      );
    }
    if (compatibility != ConnectorCompatibility.compatible &&
        this.matchingConnectors.isNotEmpty) {
      throw ArgumentError(
        'Only a compatible result can contain matching connectors.',
      );
    }
  }

  final ConnectorCompatibility compatibility;
  final List<StationConnector> matchingConnectors;
}
