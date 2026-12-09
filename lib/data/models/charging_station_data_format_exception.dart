/// Internal catalog parsing and mapping error categories.
///
/// These details stay in Data and are not part of the Domain or UI contract.
enum ChargingStationDataErrorType {
  malformedJson,
  invalidStructure,
  invalidField,
  unsupportedSchema,
  duplicateId,
  invalidDomainValue,
  legacyAccessConflict,
  assetReadFailure,
  unexpected,
}

/// A catalog error with structured context for internal diagnostics.
class ChargingStationDataFormatException extends FormatException {
  ChargingStationDataFormatException({
    required this.errorType,
    required this.fieldPath,
    this.featureId,
    this.cause,
    this.causeStackTrace,
    String? message,
  }) : super(message ?? 'Invalid charging-station catalog data.');

  final ChargingStationDataErrorType errorType;
  final String fieldPath;
  final String? featureId;
  final Object? cause;
  final StackTrace? causeStackTrace;

  ChargingStationDataFormatException withFeatureId(String? id) =>
      featureId != null || id == null
      ? this
      : ChargingStationDataFormatException(
          errorType: errorType,
          fieldPath: fieldPath,
          featureId: id,
          cause: cause,
          causeStackTrace: causeStackTrace,
          message: message,
        );
}
