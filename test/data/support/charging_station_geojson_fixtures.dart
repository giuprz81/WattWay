import 'dart:convert';

String chargingStationCatalog(
  List<Map<String, Object?>> features, {
  String catalogVersion = 'fixture-v1',
}) => jsonEncode({
  'type': 'FeatureCollection',
  'schemaVersion': '1.0.0',
  'catalogVersion': catalogVersion,
  'features': features,
});

Map<String, Object?> chargingStationFeature({
  String id = 'station-a',
  double longitude = -78.5,
  double latitude = -0.2,
  bool? publicAccessConfirmed = true,
  bool includeAccessConfirmation = true,
  String? establishmentType,
  bool includeEstablishmentType = false,
  String? accessType,
  bool includeAccessType = false,
  String? infrastructureVerificationStatus,
  bool includeInfrastructureVerificationStatus = false,
  String? infrastructureVerificationAt,
  bool includeInfrastructureVerificationAt = false,
  Map<String, Object?> extraProperties = const {},
  List<Map<String, Object?>>? sources,
  List<Map<String, Object?>>? connectorSummaries,
  List<Map<String, Object?>>? chargingPoints,
  List<Map<String, Object?>>? attributeEvidence,
  List<Map<String, Object?>>? availabilityObservations,
}) {
  final properties = <String, Object?>{
    'countryCode': 'EC',
    'city': 'Fixture City',
    'province': 'Fixture Province',
    'sources':
        sources ??
        [
          {
            'sourceName': 'Fixture source',
            'externalId': 'source-station-$id',
            'url': 'https://fixture.invalid/$id',
            'licenseReference': 'Fixture license reference',
            'sourceUpdatedAt': '2026-01-01T10:00:00Z',
            'importedAt': '2026-01-02T10:00:00Z',
            'lastVerifiedAt': '2026-01-03T10:00:00Z',
            'verificationStatus': 'verified',
          },
        ],
    'verificationStatus': 'verified',
    'lastVerifiedAt': '2026-01-03T10:00:00Z',
    'connectorInformationCompleteness': 'complete',
    ...extraProperties,
  };
  if (includeAccessConfirmation) {
    properties['publicAccessConfirmed'] = publicAccessConfirmed;
  }
  if (includeEstablishmentType) {
    properties['establishmentType'] = establishmentType;
  }
  if (includeAccessType) properties['accessType'] = accessType;
  if (includeInfrastructureVerificationStatus) {
    properties['infrastructureVerificationStatus'] =
        infrastructureVerificationStatus;
  }
  if (includeInfrastructureVerificationAt) {
    properties['infrastructureVerificationAt'] = infrastructureVerificationAt;
  }
  if (connectorSummaries != null) {
    properties['connectorSummaries'] = connectorSummaries;
  }
  if (chargingPoints != null) properties['chargingPoints'] = chargingPoints;
  if (attributeEvidence != null) {
    properties['attributeEvidence'] = attributeEvidence;
  }
  if (availabilityObservations != null) {
    properties['availabilityObservations'] = availabilityObservations;
  }

  return {
    'type': 'Feature',
    'id': id,
    'geometry': {
      'type': 'Point',
      'coordinates': [longitude, latitude],
    },
    'properties': properties,
  };
}
