import 'charging_station_data_format_exception.dart';

Map<String, Object?> readJsonMap(Object? value, String context) {
  if (value is! Map) {
    throw _invalid(
      ChargingStationDataErrorType.invalidStructure,
      context,
      '$context must be an object.',
    );
  }
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    if (entry.key is! String) {
      throw _invalid(
        ChargingStationDataErrorType.invalidStructure,
        context,
        '$context contains a non-string key.',
      );
    }
    result[entry.key as String] = entry.value;
  }
  return result;
}

String requiredJsonString(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value is! String || value.trim().isEmpty) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be a non-empty string.',
    );
  }
  return value;
}

String? optionalJsonString(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value == null) return null;
  if (value is! String) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be a string or null.',
    );
  }
  return value;
}

List<Object?>? optionalJsonList(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value == null) return null;
  if (value is! List) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be an array or null.',
    );
  }
  return value.cast<Object?>();
}

List<Object?> requiredJsonList(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value is! List) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be an array.',
    );
  }
  return value.cast<Object?>();
}

double? optionalJsonNumber(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value == null) return null;
  if (value is! num || !value.toDouble().isFinite) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be a finite number or null.',
    );
  }
  return value.toDouble();
}

int? optionalJsonInteger(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value == null) return null;
  if (value is! int) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be an integer or null.',
    );
  }
  return value;
}

DateTime? optionalJsonDate(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value == null) return null;
  if (value is! String) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key must be an ISO-8601 string or null.',
    );
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw _invalid(
      ChargingStationDataErrorType.invalidField,
      '$context.$key',
      '$context.$key is not a valid ISO-8601 date.',
    );
  }
  return parsed;
}

ChargingStationDataFormatException _invalid(
  ChargingStationDataErrorType errorType,
  String fieldPath,
  String message,
) => ChargingStationDataFormatException(
  errorType: errorType,
  fieldPath: fieldPath,
  message: message,
);
