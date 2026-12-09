import '../../domain/entities/geo_coordinate.dart';
import 'charging_station_data_format_exception.dart';
import 'charging_station_json_utils.dart';

class ChargingStationModel {
  const ChargingStationModel({
    required this.id,
    required this.longitude,
    required this.latitude,
    required this.countryCode,
    required this.sources,
    required this.publicAccessConfirmed,
    this.name,
    this.establishmentType,
    this.accessType,
    this.accessTypeWasExplicit = false,
    this.infrastructureVerificationStatus,
    this.infrastructureVerificationAt,
    this.operatorName,
    this.address,
    this.city,
    this.province,
    this.openingHours,
    this.accessConditions,
    this.additionalDetails,
    this.chargingPoints,
    this.connectorSummaries,
    this.connectorInformationCompleteness,
    this.verificationStatus,
    this.lastVerifiedAt,
    this.attributeEvidence = const [],
    this.availabilityObservations = const [],
  });

  final String id;
  final double longitude;
  final double latitude;
  final String countryCode;
  final bool? publicAccessConfirmed;
  final String? name;
  final String? establishmentType;

  /// Canonical wire name after legacy fallback is applied by [fromGeoJson].
  final String? accessType;
  final bool accessTypeWasExplicit;
  final String? infrastructureVerificationStatus;
  final DateTime? infrastructureVerificationAt;
  final String? operatorName;
  final String? address;
  final String? city;
  final String? province;
  final String? openingHours;
  final String? accessConditions;
  final String? additionalDetails;
  final List<ChargingPointModel>? chargingPoints;
  final List<StationConnectorModel>? connectorSummaries;
  final String? connectorInformationCompleteness;
  final List<StationSourceRecordModel> sources;
  final String? verificationStatus;
  final DateTime? lastVerifiedAt;
  final List<StationAttributeEvidenceModel> attributeEvidence;
  final List<ChargingAvailabilityObservationModel> availabilityObservations;

  factory ChargingStationModel.fromGeoJson(
    Object? value, {
    required int featureIndex,
  }) {
    final context = 'features[$featureIndex]';
    final feature = readJsonMap(value, context);
    if (feature['type'] != 'Feature') {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.type',
        message: '$context.type must be Feature.',
      );
    }
    final idValue = feature['id'];
    if (idValue is! String || idValue.trim().isEmpty) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.id',
        message: '$context.id must be a non-empty string.',
      );
    }
    final geometry = readJsonMap(feature['geometry'], '$context.geometry');
    if (geometry['type'] != 'Point') {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.geometry.type',
        message: '$context.geometry.type must be Point.',
      );
    }
    final coordinates = geometry['coordinates'];
    if (coordinates is! List || coordinates.length != 2) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.geometry.coordinates',
        message: '$context.geometry.coordinates must be [longitude, latitude].',
      );
    }
    final longitude = _coordinateNumber(
      coordinates[0],
      '$context.geometry.coordinates[0]',
    );
    final latitude = _coordinateNumber(
      coordinates[1],
      '$context.geometry.coordinates[1]',
    );
    final properties = readJsonMap(
      feature['properties'],
      '$context.properties',
    );
    final publicAccess = properties['publicAccessConfirmed'];
    if (publicAccess != null && publicAccess is! bool) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.properties.publicAccessConfirmed',
        message:
            '$context.properties.publicAccessConfirmed must be boolean or null.',
      );
    }
    final accessTypeWasExplicit = properties.containsKey('accessType');
    final accessType = accessTypeWasExplicit
        ? requiredJsonString(properties, 'accessType', '$context.properties')
        : publicAccess == true
        ? 'public'
        : 'unknown';
    final establishmentType = optionalJsonString(
      properties,
      'establishmentType',
      '$context.properties',
    );
    final infrastructureVerificationStatus =
        optionalJsonString(
          properties,
          'infrastructureVerificationStatus',
          '$context.properties',
        ) ??
        'pending';
    final infrastructureVerificationAt = optionalJsonDate(
      properties,
      'infrastructureVerificationAt',
      '$context.properties',
    );
    final sourceValues = requiredJsonList(
      properties,
      'sources',
      '$context.properties',
    );
    final sources = <StationSourceRecordModel>[];
    for (var index = 0; index < sourceValues.length; index++) {
      sources.add(
        StationSourceRecordModel.fromJson(
          sourceValues[index],
          context: '$context.properties.sources[$index]',
        ),
      );
    }

    final rawPoints = optionalJsonList(
      properties,
      'chargingPoints',
      '$context.properties',
    );
    final points = rawPoints == null
        ? null
        : [
            for (var index = 0; index < rawPoints.length; index++)
              ChargingPointModel.fromJson(
                rawPoints[index],
                context: '$context.properties.chargingPoints[$index]',
              ),
          ];
    final rawSummaries = optionalJsonList(
      properties,
      'connectorSummaries',
      '$context.properties',
    );
    final summaries = rawSummaries == null
        ? null
        : [
            for (var index = 0; index < rawSummaries.length; index++)
              StationConnectorModel.fromJson(
                rawSummaries[index],
                context: '$context.properties.connectorSummaries[$index]',
              ),
          ];

    final rawAttributeEvidence = optionalJsonList(
      properties,
      'attributeEvidence',
      '$context.properties',
    );
    final attributeEvidence = rawAttributeEvidence == null
        ? const <StationAttributeEvidenceModel>[]
        : [
            for (var index = 0; index < rawAttributeEvidence.length; index++)
              StationAttributeEvidenceModel.fromJson(
                rawAttributeEvidence[index],
                context: '$context.properties.attributeEvidence[$index]',
              ),
          ];
    final rawAvailabilityObservations = optionalJsonList(
      properties,
      'availabilityObservations',
      '$context.properties',
    );
    final availabilityObservations = rawAvailabilityObservations == null
        ? const <ChargingAvailabilityObservationModel>[]
        : [
            for (
              var index = 0;
              index < rawAvailabilityObservations.length;
              index++
            )
              ChargingAvailabilityObservationModel.fromJson(
                rawAvailabilityObservations[index],
                context: '$context.properties.availabilityObservations[$index]',
              ),
          ];

    _validateStationReferences(
      context: context,
      stationId: idValue,
      sources: sources,
      chargingPoints: points,
      connectorSummaries: summaries,
      attributeEvidence: attributeEvidence,
      availabilityObservations: availabilityObservations,
      accessType: accessType,
      infrastructureVerificationStatus: infrastructureVerificationStatus,
    );

    return ChargingStationModel(
      id: idValue,
      longitude: longitude,
      latitude: latitude,
      countryCode: requiredJsonString(
        properties,
        'countryCode',
        '$context.properties',
      ),
      publicAccessConfirmed: publicAccess as bool?,
      name: optionalJsonString(properties, 'name', '$context.properties'),
      establishmentType: establishmentType,
      accessType: accessType,
      accessTypeWasExplicit: accessTypeWasExplicit,
      infrastructureVerificationStatus: infrastructureVerificationStatus,
      infrastructureVerificationAt: infrastructureVerificationAt,
      operatorName: optionalJsonString(
        properties,
        'operatorName',
        '$context.properties',
      ),
      address: optionalJsonString(properties, 'address', '$context.properties'),
      city: optionalJsonString(properties, 'city', '$context.properties'),
      province: optionalJsonString(
        properties,
        'province',
        '$context.properties',
      ),
      openingHours: optionalJsonString(
        properties,
        'openingHours',
        '$context.properties',
      ),
      accessConditions: optionalJsonString(
        properties,
        'accessConditions',
        '$context.properties',
      ),
      additionalDetails: optionalJsonString(
        properties,
        'additionalDetails',
        '$context.properties',
      ),
      chargingPoints: points,
      connectorSummaries: summaries,
      connectorInformationCompleteness: optionalJsonString(
        properties,
        'connectorInformationCompleteness',
        '$context.properties',
      ),
      sources: List<StationSourceRecordModel>.unmodifiable(sources),
      verificationStatus: optionalJsonString(
        properties,
        'verificationStatus',
        '$context.properties',
      ),
      lastVerifiedAt: optionalJsonDate(
        properties,
        'lastVerifiedAt',
        '$context.properties',
      ),
      attributeEvidence: List.unmodifiable(attributeEvidence),
      availabilityObservations: List.unmodifiable(availabilityObservations),
    );
  }

  /// Serializes a GeoJSON Feature using stable property names and enum names.
  Map<String, Object?> toGeoJson() => {
    'type': 'Feature',
    'id': id,
    'geometry': {
      'type': 'Point',
      'coordinates': [longitude, latitude],
    },
    'properties': {
      'countryCode': countryCode,
      'publicAccessConfirmed': publicAccessConfirmed,
      'name': name,
      'establishmentType': establishmentType,
      'accessType': accessType,
      'infrastructureVerificationStatus': infrastructureVerificationStatus,
      'infrastructureVerificationAt': infrastructureVerificationAt
          ?.toIso8601String(),
      'operatorName': operatorName,
      'address': address,
      'city': city,
      'province': province,
      'openingHours': openingHours,
      'accessConditions': accessConditions,
      'additionalDetails': additionalDetails,
      'chargingPoints': chargingPoints?.map((point) => point.toJson()).toList(),
      'connectorSummaries': connectorSummaries
          ?.map((connector) => connector.toJson())
          .toList(),
      'connectorInformationCompleteness': connectorInformationCompleteness,
      'sources': sources.map((source) => source.toJson()).toList(),
      'verificationStatus': verificationStatus,
      'lastVerifiedAt': lastVerifiedAt?.toIso8601String(),
      'attributeEvidence': attributeEvidence
          .map((evidence) => evidence.toJson())
          .toList(),
      'availabilityObservations': availabilityObservations
          .map((observation) => observation.toJson())
          .toList(),
    },
  };

  static double _coordinateNumber(Object? value, String context) {
    if (value is! num || !value.toDouble().isFinite) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: context,
        message: '$context must be a finite number.',
      );
    }
    return value.toDouble();
  }
}

class ChargingPointModel {
  const ChargingPointModel({
    required this.id,
    this.sourceId,
    this.connectors,
    this.availability,
    this.availabilityObservedAt,
  });

  final String id;

  /// Opaque point identifier carried from the source, not a catalog
  /// `StationSourceRecord.id` reference.
  final String? sourceId;
  final List<StationConnectorModel>? connectors;
  final String? availability;
  final DateTime? availabilityObservedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'sourceId': sourceId,
    'connectors': connectors?.map((connector) => connector.toJson()).toList(),
    'availability': availability,
    'availabilityObservedAt': availabilityObservedAt?.toIso8601String(),
  };

  factory ChargingPointModel.fromJson(Object? json, {required String context}) {
    final values = readJsonMap(json, context);
    final rawConnectors = optionalJsonList(values, 'connectors', context);
    return ChargingPointModel(
      id: requiredJsonString(values, 'id', context),
      sourceId: optionalJsonString(values, 'sourceId', context),
      availability: optionalJsonString(values, 'availability', context),
      availabilityObservedAt: optionalJsonDate(
        values,
        'availabilityObservedAt',
        context,
      ),
      connectors: rawConnectors == null
          ? null
          : List<StationConnectorModel>.unmodifiable([
              for (var index = 0; index < rawConnectors.length; index++)
                StationConnectorModel.fromJson(
                  rawConnectors[index],
                  context: '$context.connectors[$index]',
                ),
            ]),
    );
  }
}

class StationConnectorModel {
  const StationConnectorModel({
    this.id,
    this.type,
    this.sourceTypeLabel,
    this.maxPowerKw,
    this.quantity,
    this.availability,
    this.availabilityObservedAt,
  });

  /// Stable source/catalog identity. It is intentionally nullable for legacy
  /// records and is never synthesized from list position or connector data.
  final String? id;
  final String? type;
  final String? sourceTypeLabel;
  final double? maxPowerKw;
  final int? quantity;
  final String? availability;
  final DateTime? availabilityObservedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type,
    'sourceTypeLabel': sourceTypeLabel,
    'maxPowerKw': maxPowerKw,
    'quantity': quantity,
    'availability': availability,
    'availabilityObservedAt': availabilityObservedAt?.toIso8601String(),
  };

  factory StationConnectorModel.fromJson(
    Object? json, {
    required String context,
  }) {
    final values = readJsonMap(json, context);
    return StationConnectorModel(
      id: _optionalStableId(values, 'id', context),
      type: optionalJsonString(values, 'type', context),
      sourceTypeLabel: optionalJsonString(values, 'sourceTypeLabel', context),
      maxPowerKw: optionalJsonNumber(values, 'maxPowerKw', context),
      quantity: optionalJsonInteger(values, 'quantity', context),
      availability: optionalJsonString(values, 'availability', context),
      availabilityObservedAt: optionalJsonDate(
        values,
        'availabilityObservedAt',
        context,
      ),
    );
  }
}

class StationSourceRecordModel {
  const StationSourceRecordModel({
    required this.sourceName,
    required this.importedAt,
    this.id,
    this.externalId,
    this.url,
    this.licenseReference,
    this.sourceUpdatedAt,
    this.lastVerifiedAt,
    this.verificationStatus,
  });

  /// Stable identity used by evidence references; absent in legacy records.
  final String? id;
  final String sourceName;
  final String? externalId;
  final String? url;
  final String? licenseReference;
  final DateTime? sourceUpdatedAt;
  final DateTime importedAt;
  final DateTime? lastVerifiedAt;
  final String? verificationStatus;

  Map<String, Object?> toJson() => {
    'id': id,
    'sourceName': sourceName,
    'externalId': externalId,
    'url': url,
    'licenseReference': licenseReference,
    'sourceUpdatedAt': sourceUpdatedAt?.toIso8601String(),
    'importedAt': importedAt.toIso8601String(),
    'lastVerifiedAt': lastVerifiedAt?.toIso8601String(),
    'verificationStatus': verificationStatus,
  };

  factory StationSourceRecordModel.fromJson(
    Object? json, {
    required String context,
  }) {
    final values = readJsonMap(json, context);
    final importedAt = optionalJsonDate(values, 'importedAt', context);
    if (importedAt == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.importedAt',
        message: '$context.importedAt is required.',
      );
    }
    return StationSourceRecordModel(
      id: _optionalStableId(values, 'id', context),
      sourceName: requiredJsonString(values, 'sourceName', context),
      importedAt: importedAt,
      externalId: optionalJsonString(values, 'externalId', context),
      url: optionalJsonString(values, 'url', context),
      licenseReference: optionalJsonString(values, 'licenseReference', context),
      sourceUpdatedAt: optionalJsonDate(values, 'sourceUpdatedAt', context),
      lastVerifiedAt: optionalJsonDate(values, 'lastVerifiedAt', context),
      verificationStatus: optionalJsonString(
        values,
        'verificationStatus',
        context,
      ),
    );
  }
}

class StationAttributeEvidenceModel {
  const StationAttributeEvidenceModel({
    required this.attribute,
    required this.sourceId,
    this.verificationStatus,
    this.connectorId,
    this.verifiedAt,
    this.coordinateValue,
  });

  final String attribute;
  final String sourceId;
  final String? connectorId;
  final String? verificationStatus;
  final DateTime? verifiedAt;

  /// Exact pair serialized in GeoJSON order: [longitude, latitude].
  final GeoCoordinate? coordinateValue;

  Map<String, Object?> toJson() => {
    'attribute': attribute,
    'sourceId': sourceId,
    'connectorId': connectorId,
    'verificationStatus': verificationStatus,
    'verifiedAt': verifiedAt?.toIso8601String(),
    'coordinateValue': coordinateValue == null
        ? null
        : [coordinateValue!.longitude, coordinateValue!.latitude],
  };

  factory StationAttributeEvidenceModel.fromJson(
    Object? json, {
    required String context,
  }) {
    final values = readJsonMap(json, context);
    return StationAttributeEvidenceModel(
      attribute: requiredJsonString(values, 'attribute', context),
      sourceId: requiredJsonString(values, 'sourceId', context),
      connectorId: _optionalStableId(values, 'connectorId', context),
      verificationStatus: optionalJsonString(
        values,
        'verificationStatus',
        context,
      ),
      verifiedAt: optionalJsonDate(values, 'verifiedAt', context),
      coordinateValue: _optionalGeoCoordinate(
        values,
        'coordinateValue',
        context,
      ),
    );
  }
}

GeoCoordinate? _optionalGeoCoordinate(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = values[key];
  if (value == null) return null;
  final fieldPath = '$context.$key';
  if (value is! List || value.length != 2) {
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: fieldPath,
      message: '$fieldPath must be [longitude, latitude] or null.',
    );
  }

  double coordinateNumber(Object? coordinate, String coordinatePath) {
    if (coordinate is! num || !coordinate.toDouble().isFinite) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: coordinatePath,
        message: '$coordinatePath must be a finite number.',
      );
    }
    return coordinate.toDouble();
  }

  final longitude = coordinateNumber(value[0], '$fieldPath[0]');
  final latitude = coordinateNumber(value[1], '$fieldPath[1]');
  try {
    return GeoCoordinate(latitude: latitude, longitude: longitude);
  } on ArgumentError catch (error, stackTrace) {
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: fieldPath,
      message: '$fieldPath contains coordinates outside WGS84 limits.',
      cause: error,
      causeStackTrace: stackTrace,
    );
  }
}

class ChargingAvailabilityObservationModel {
  const ChargingAvailabilityObservationModel({
    required this.availability,
    required this.sourceId,
    required this.observedAt,
    this.verificationStatus,
    this.connectorId,
  });

  final String availability;
  final String sourceId;
  final String? connectorId;
  final DateTime observedAt;
  final String? verificationStatus;

  Map<String, Object?> toJson() => {
    'availability': availability,
    'sourceId': sourceId,
    'connectorId': connectorId,
    'observedAt': observedAt.toIso8601String(),
    'verificationStatus': verificationStatus,
  };

  factory ChargingAvailabilityObservationModel.fromJson(
    Object? json, {
    required String context,
  }) {
    final values = readJsonMap(json, context);
    final observedAt = optionalJsonDate(values, 'observedAt', context);
    if (observedAt == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$context.observedAt',
        message: '$context.observedAt is required.',
      );
    }
    return ChargingAvailabilityObservationModel(
      availability: requiredJsonString(values, 'availability', context),
      sourceId: requiredJsonString(values, 'sourceId', context),
      connectorId: _optionalStableId(values, 'connectorId', context),
      observedAt: observedAt,
      verificationStatus: optionalJsonString(
        values,
        'verificationStatus',
        context,
      ),
    );
  }
}

String? _optionalStableId(
  Map<String, Object?> values,
  String key,
  String context,
) {
  final value = optionalJsonString(values, key, context);
  if (value != null && value.trim().isEmpty) {
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: '$context.$key',
      message: '$context.$key must not be blank when provided.',
    );
  }
  return value;
}

void _validateStationReferences({
  required String context,
  required String stationId,
  required List<StationSourceRecordModel> sources,
  required List<ChargingPointModel>? chargingPoints,
  required List<StationConnectorModel>? connectorSummaries,
  required List<StationAttributeEvidenceModel> attributeEvidence,
  required List<ChargingAvailabilityObservationModel> availabilityObservations,
  required String accessType,
  required String infrastructureVerificationStatus,
}) {
  final sourceIds = <String>{};
  for (var index = 0; index < sources.length; index++) {
    final sourceId = sources[index].id;
    if (sourceId != null && !sourceIds.add(sourceId)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.duplicateId,
        fieldPath: '$context.properties.sources[$index].id',
        featureId: stationId,
        message: 'Duplicate source ID "$sourceId" within station.',
      );
    }
  }

  final connectorsById = <String, StationConnectorModel>{};
  void addConnector(StationConnectorModel connector, String path) {
    final id = connector.id;
    if (id == null) return;
    if (connectorsById.containsKey(id)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.duplicateId,
        fieldPath: '$path.id',
        featureId: stationId,
        message: 'Duplicate connector ID "$id" within station.',
      );
    }
    connectorsById[id] = connector;
  }

  for (var index = 0; index < (connectorSummaries?.length ?? 0); index++) {
    addConnector(
      connectorSummaries![index],
      '$context.properties.connectorSummaries[$index]',
    );
  }
  final pointIds = <String>{};
  for (
    var pointIndex = 0;
    pointIndex < (chargingPoints?.length ?? 0);
    pointIndex++
  ) {
    final point = chargingPoints![pointIndex];
    if (!pointIds.add(point.id)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.duplicateId,
        fieldPath: '$context.properties.chargingPoints[$pointIndex].id',
        featureId: stationId,
        message: 'Duplicate charging point ID "${point.id}" within station.',
      );
    }
    final connectors = point.connectors ?? const [];
    for (
      var connectorIndex = 0;
      connectorIndex < connectors.length;
      connectorIndex++
    ) {
      addConnector(
        connectors[connectorIndex],
        '$context.properties.chargingPoints[$pointIndex].connectors[$connectorIndex]',
      );
    }
  }

  void validateReference({
    required String sourceId,
    required String? connectorId,
    required String path,
  }) {
    if (!sourceIds.contains(sourceId)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.sourceId',
        featureId: stationId,
        message: 'Reference to an unknown or unidentified source.',
      );
    }
    if (connectorId != null && !connectorsById.containsKey(connectorId)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.connectorId',
        featureId: stationId,
        message: 'Reference to an unknown connector ID.',
      );
    }
  }

  const connectorAttributes = {'connectorType', 'connectorPower'};
  const stationAttributes = {'coordinates', 'infrastructure', 'access'};
  for (var index = 0; index < attributeEvidence.length; index++) {
    final evidence = attributeEvidence[index];
    final path = '$context.properties.attributeEvidence[$index]';
    validateReference(
      sourceId: evidence.sourceId,
      connectorId: evidence.connectorId,
      path: path,
    );
    if (!connectorAttributes.contains(evidence.attribute) &&
        !stationAttributes.contains(evidence.attribute)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.attribute',
        featureId: stationId,
        message: 'Unsupported attribute evidence type.',
      );
    }
    if (connectorAttributes.contains(evidence.attribute) !=
        (evidence.connectorId != null)) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.connectorId',
        featureId: stationId,
        message: 'Connector attributes require connectorId; station attributes do not.',
      );
    }
    if (evidence.attribute == 'connectorType' ||
        evidence.attribute == 'connectorPower') {
      final connector = connectorsById[evidence.connectorId];
      final hasReportedValue = evidence.attribute == 'connectorType'
          ? connector?.type != null || connector?.sourceTypeLabel != null
          : connector?.maxPowerKw != null;
      if (!hasReportedValue) {
        throw ChargingStationDataFormatException(
          errorType: ChargingStationDataErrorType.invalidField,
          fieldPath: '$path.attribute',
          featureId: stationId,
          message: 'Evidence does not match a reported connector attribute.',
        );
      }
    }
    if (evidence.attribute == 'infrastructure' &&
        (evidence.connectorId != null ||
            infrastructureVerificationStatus == 'pending')) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.attribute',
        featureId: stationId,
        message: 'Infrastructure evidence requires a resolved station value.',
      );
    }
    if (evidence.attribute == 'coordinates' &&
        evidence.verificationStatus == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.verificationStatus',
        featureId: stationId,
        message:
            'Coordinate evidence requires an explicit verification status.',
      );
    }
    if (evidence.attribute == 'coordinates' && evidence.verifiedAt == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.verifiedAt',
        featureId: stationId,
        message: 'Coordinate evidence requires a verification date.',
      );
    }
    if (evidence.attribute == 'coordinates' &&
        evidence.coordinateValue == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.coordinateValue',
        featureId: stationId,
        message: 'Coordinate evidence requires an exact coordinate value.',
      );
    }
    if (evidence.attribute != 'coordinates' &&
        evidence.coordinateValue != null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.coordinateValue',
        featureId: stationId,
        message: 'Only coordinate evidence may contain coordinateValue.',
      );
    }
    if (evidence.attribute == 'access' && accessType == 'unknown') {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: '$path.attribute',
        featureId: stationId,
        message: 'Access evidence requires an identified access value.',
      );
    }
  }

  for (var index = 0; index < availabilityObservations.length; index++) {
    final observation = availabilityObservations[index];
    final path = '$context.properties.availabilityObservations[$index]';
    validateReference(
      sourceId: observation.sourceId,
      connectorId: observation.connectorId,
      path: path,
    );
  }
}
