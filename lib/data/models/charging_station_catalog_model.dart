import 'dart:convert';

import 'charging_station_data_format_exception.dart';
import 'charging_station_json_utils.dart';
import 'charging_station_model.dart';

/// Parsed GeoJSON FeatureCollection and WattWay catalog metadata.
class ChargingStationCatalogModel {
  const ChargingStationCatalogModel({
    required this.schemaVersion,
    required this.catalogVersion,
    required this.features,
  });

  static const supportedSchemaVersion = '1.0.0';

  final String schemaVersion;
  final String catalogVersion;
  final List<ChargingStationModel> features;

  Map<String, Object?> toJson() => {
    'type': 'FeatureCollection',
    'schemaVersion': schemaVersion,
    'catalogVersion': catalogVersion,
    'features': features.map((feature) => feature.toGeoJson()).toList(),
  };

  String encode() => jsonEncode(toJson());

  factory ChargingStationCatalogModel.decode(String source) {
    try {
      return ChargingStationCatalogModel.fromJson(jsonDecode(source));
    } on ChargingStationDataFormatException {
      rethrow;
    } on FormatException catch (error, stackTrace) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.malformedJson,
        fieldPath: r'$',
        message: 'Catalog is not valid JSON.',
        cause: error,
        causeStackTrace: stackTrace,
      );
    } on TypeError catch (error, stackTrace) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidStructure,
        fieldPath: r'$',
        message: 'Catalog JSON has an invalid structure.',
        cause: error,
        causeStackTrace: stackTrace,
      );
    }
  }

  factory ChargingStationCatalogModel.fromJson(Object? json) {
    final root = readJsonMap(json, 'catalog');
    if (root['type'] != 'FeatureCollection') {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: 'catalog.type',
        message: 'Catalog type must be FeatureCollection.',
      );
    }
    final schemaVersion = requiredJsonString(root, 'schemaVersion', 'catalog');
    if (schemaVersion != supportedSchemaVersion) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.unsupportedSchema,
        fieldPath: 'catalog.schemaVersion',
        message: 'Unsupported schemaVersion: $schemaVersion.',
      );
    }
    final catalogVersion = requiredJsonString(
      root,
      'catalogVersion',
      'catalog',
    );
    final rawFeatures = requiredJsonList(root, 'features', 'catalog');
    final features = <ChargingStationModel>[];
    final ids = <String>{};
    for (var index = 0; index < rawFeatures.length; index++) {
      final rawFeature = rawFeatures[index];
      late final ChargingStationModel feature;
      try {
        feature = ChargingStationModel.fromGeoJson(
          rawFeature,
          featureIndex: index,
        );
      } on ChargingStationDataFormatException catch (error) {
        throw error.withFeatureId(_featureId(rawFeature));
      } on FormatException catch (error, stackTrace) {
        throw ChargingStationDataFormatException(
          errorType: ChargingStationDataErrorType.invalidStructure,
          fieldPath: 'features[$index]',
          featureId: _featureId(rawFeature),
          message: 'Feature $index is invalid.',
          cause: error,
          causeStackTrace: stackTrace,
        );
      } on TypeError catch (error, stackTrace) {
        throw ChargingStationDataFormatException(
          errorType: ChargingStationDataErrorType.invalidStructure,
          fieldPath: 'features[$index]',
          featureId: _featureId(rawFeature),
          message: 'Feature $index has an invalid structure.',
          cause: error,
          causeStackTrace: stackTrace,
        );
      }
      if (!ids.add(feature.id)) {
        throw ChargingStationDataFormatException(
          errorType: ChargingStationDataErrorType.duplicateId,
          fieldPath: 'features[$index].id',
          featureId: feature.id,
          message: 'Duplicate station ID "${feature.id}".',
        );
      }
      features.add(feature);
    }
    return ChargingStationCatalogModel(
      schemaVersion: schemaVersion,
      catalogVersion: catalogVersion,
      features: List<ChargingStationModel>.unmodifiable(features),
    );
  }

  static String? _featureId(Object? rawFeature) {
    if (rawFeature is! Map) return null;
    final id = rawFeature['id'];
    return id is String && id.trim().isNotEmpty ? id : null;
  }
}
