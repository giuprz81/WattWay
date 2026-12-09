import '../models/charging_station_data_format_exception.dart';

enum ChargingStationCatalogDiagnosticSeverity { warning, error }

/// Internal warning or error reported while loading a catalog.
///
/// This is deliberately a Data-layer type; repository failures exposed to
/// Domain remain semantic and contain no parsing details.
class ChargingStationCatalogDiagnostic {
  const ChargingStationCatalogDiagnostic({
    required this.errorType,
    required this.fieldPath,
    this.message = '',
    this.severity = ChargingStationCatalogDiagnosticSeverity.error,
    this.cause,
    this.stackTrace,
    this.featureId,
  });

  final ChargingStationDataErrorType errorType;
  final String fieldPath;
  final String message;
  final ChargingStationCatalogDiagnosticSeverity severity;
  final String? featureId;
  final Object? cause;
  final StackTrace? stackTrace;
}

typedef ChargingStationCatalogDiagnosticReporter = void Function(
  ChargingStationCatalogDiagnostic diagnostic,
);
