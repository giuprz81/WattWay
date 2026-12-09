import '../models/charging_station_model.dart';

enum ChargingStationPublicationIssueCategory {
  blockingError,
  warning,
  integrityProblem,
}

enum ChargingStationPublicationIssueCode {
  emptyStationId,
  duplicateStationId,
  missingDisplayName,
  cityMissing,
  cityNotQuito,
  countryNotEcuador,
  invalidCoordinates,
  coordinateEvidenceMissing,
  coordinateEvidenceDateMissing,
  coordinateEvidenceNotVerified,
  coordinateEvidenceMismatch,
  infrastructureNotConfirmed,
  infrastructureVerificationDateMissing,
  infrastructureEvidenceMissing,
  infrastructureEvidenceNotVerified,
  duplicateSourceId,
  evidenceSourceMissing,
  sourceNameMissing,
  sourceReferenceMissing,
  sourceNotVerified,
  sourceVerificationDateMissing,
  chargingPointIdMissing,
  duplicateChargingPointId,
  connectorIdBlank,
  duplicateConnectorId,
  connectorEvidenceReferenceInvalid,
  unsupportedEvidenceAttribute,
  evidenceConnectorShapeInvalid,
  unsupportedAccessType,
  customersOnlyAccess,
  unknownAccess,
}

/// One actionable diagnostic from validating a catalog for publication.
class ChargingStationPublicationIssue {
  const ChargingStationPublicationIssue({
    required this.category,
    required this.code,
    required this.message,
    required this.stationIndex,
    this.stationId,
    this.attribute,
    this.sourceId,
    this.connectorId,
  });

  final ChargingStationPublicationIssueCategory category;
  final ChargingStationPublicationIssueCode code;
  final String message;
  final int stationIndex;
  final String? stationId;
  final String? attribute;
  final String? sourceId;
  final String? connectorId;

  bool get blocksPublication =>
      category != ChargingStationPublicationIssueCategory.warning;
}

/// Complete validation report. Warnings preserve a usable but qualified
/// record; errors and integrity problems block publication.
class ChargingStationCatalogPublicationReport {
  ChargingStationCatalogPublicationReport({
    required Iterable<ChargingStationPublicationIssue> issues,
    required Iterable<String> limitations,
  }) : issues = List.unmodifiable(issues),
       limitations = List.unmodifiable(limitations);

  final List<ChargingStationPublicationIssue> issues;
  final List<String> limitations;

  bool get isPublishable => !issues.any((issue) => issue.blocksPublication);

  List<ChargingStationPublicationIssue> get blockingErrors => List.unmodifiable(
    issues.where(
      (issue) =>
          issue.category ==
          ChargingStationPublicationIssueCategory.blockingError,
    ),
  );

  List<ChargingStationPublicationIssue> get warnings => List.unmodifiable(
    issues.where(
      (issue) =>
          issue.category == ChargingStationPublicationIssueCategory.warning,
    ),
  );

  List<ChargingStationPublicationIssue> get integrityProblems =>
      List.unmodifiable(
        issues.where(
          (issue) =>
              issue.category ==
              ChargingStationPublicationIssueCategory.integrityProblem,
        ),
      );
}

/// Applies operational-publication criteria to already parsed catalog models.
///
/// This does not parse GeoJSON, map models to Domain, filter records, or infer
/// operational availability. It can aggregate semantic publication issues
/// across all supplied models. Malformed JSON and non-Point GeoJSON remain the
/// parser's responsibility because [ChargingStationModel] represents a parsed
/// Point and does not retain the original geometry type.
class ChargingStationCatalogPublicationValidator {
  const ChargingStationCatalogPublicationValidator();

  static const List<String> _limitations = [
    'Quito coverage is checked only against the declared city field; no exact '
        'geographic boundary or alias list is defined, and coordinates are '
        'not used to infer the city.',
    'Station and source identifiers are checked for presence and uniqueness '
        'in this catalog snapshot; their historical stability cannot be '
        'proven without prior catalog versions.',
    'Availability is not a publication requirement and no freshness window '
        'is defined. This validator does not claim that a charger is '
        'currently operational.',
    'No minimum catalog size is defined. An empty catalog has no '
        'station-level issues, so operational usefulness must be decided '
        'separately before publication.',
    'GeoJSON Point structure is validated before this validator receives a '
        'ChargingStationModel; parser failures cannot be aggregated here.',
  ];

  ChargingStationCatalogPublicationReport validate(
    Iterable<ChargingStationModel> stations,
  ) {
    final stationList = stations.toList(growable: false);
    final issues = <ChargingStationPublicationIssue>[];
    final firstStationIndexById = <String, int>{};

    for (var index = 0; index < stationList.length; index++) {
      final station = stationList[index];
      final stationId = station.id;
      if (stationId.trim().isEmpty) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.blockingError,
          code: ChargingStationPublicationIssueCode.emptyStationId,
          message: 'Station ID must be a non-empty stable identifier.',
          stationIndex: index,
          stationId: stationId,
          attribute: 'id',
        );
      } else {
        final firstIndex = firstStationIndexById.putIfAbsent(
          stationId,
          () => index,
        );
        if (firstIndex != index) {
          _add(
            issues,
            category: ChargingStationPublicationIssueCategory.integrityProblem,
            code: ChargingStationPublicationIssueCode.duplicateStationId,
            message:
                'Station ID "$stationId" is duplicated; its first occurrence '
                'is at catalog index $firstIndex.',
            stationIndex: index,
            stationId: stationId,
            attribute: 'id',
          );
        }
      }

      _validateStation(station, index, issues);
    }

    return ChargingStationCatalogPublicationReport(
      issues: issues,
      limitations: _limitations,
    );
  }

  void _validateStation(
    ChargingStationModel station,
    int index,
    List<ChargingStationPublicationIssue> issues,
  ) {
    final stationId = station.id;
    if (_blank(station.name)) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.warning,
        code: ChargingStationPublicationIssueCode.missingDisplayName,
        message:
            'Station has no display name; its stable ID remains available '
            'for identification.',
        stationIndex: index,
        stationId: stationId,
        attribute: 'name',
      );
    }

    final city = _normalizeText(station.city);
    if (city == null) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.cityMissing,
        message: 'Declared city is required to verify initial Quito coverage.',
        stationIndex: index,
        stationId: stationId,
        attribute: 'city',
      );
    } else if (city != 'quito') {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.cityNotQuito,
        message: 'Declared city "$city" does not match Quito.',
        stationIndex: index,
        stationId: stationId,
        attribute: 'city',
      );
    }

    if (station.countryCode.trim().toUpperCase() != 'EC') {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.countryNotEcuador,
        message: 'Country code must be EC for the Ecuador catalog.',
        stationIndex: index,
        stationId: stationId,
        attribute: 'countryCode',
      );
    }

    final coordinatesValid =
        station.latitude.isFinite &&
        station.latitude >= -90 &&
        station.latitude <= 90 &&
        station.longitude.isFinite &&
        station.longitude >= -180 &&
        station.longitude <= 180;
    if (!coordinatesValid) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.invalidCoordinates,
        message: 'Coordinates must be finite WGS84 latitude/longitude values.',
        stationIndex: index,
        stationId: stationId,
        attribute: 'coordinates',
      );
    }

    final sourcesById = _indexSources(station, index, issues);
    final connectorIds = _validateConnectors(station, index, issues);
    _validateEvidenceReferences(
      station,
      index,
      sourcesById,
      connectorIds,
      issues,
    );
    _validateCoordinates(station, index, sourcesById, issues);
    _validateInfrastructure(station, index, sourcesById, issues);
    _validateAccess(station, index, issues);
  }

  Map<String, StationSourceRecordModel> _indexSources(
    ChargingStationModel station,
    int index,
    List<ChargingStationPublicationIssue> issues,
  ) {
    final sourcesById = <String, StationSourceRecordModel>{};
    for (
      var sourceIndex = 0;
      sourceIndex < station.sources.length;
      sourceIndex++
    ) {
      final source = station.sources[sourceIndex];
      final sourceId = source.id;
      if (_blank(sourceId)) {
        continue;
      }
      final previous = sourcesById[sourceId!];
      if (previous != null) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.duplicateSourceId,
          message: 'Source ID "$sourceId" is duplicated within the station.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'sources[$sourceIndex].id',
          sourceId: sourceId,
        );
        continue;
      }
      sourcesById[sourceId] = source;
    }
    return sourcesById;
  }

  Set<String> _validateConnectors(
    ChargingStationModel station,
    int index,
    List<ChargingStationPublicationIssue> issues,
  ) {
    final connectorIds = <String>{};
    final pointIds = <String>{};

    void addConnector(String? connectorId, String attribute) {
      if (connectorId == null) return;
      if (connectorId.trim().isEmpty) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.connectorIdBlank,
          message: 'A reported connector ID must not be blank.',
          stationIndex: index,
          stationId: station.id,
          attribute: attribute,
          connectorId: connectorId,
        );
      } else if (!connectorIds.add(connectorId)) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.duplicateConnectorId,
          message: 'Connector ID "$connectorId" is duplicated in the station.',
          stationIndex: index,
          stationId: station.id,
          attribute: attribute,
          connectorId: connectorId,
        );
      }
    }

    for (
      var pointIndex = 0;
      pointIndex < (station.chargingPoints?.length ?? 0);
      pointIndex++
    ) {
      final point = station.chargingPoints![pointIndex];
      if (point.id.trim().isEmpty) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.chargingPointIdMissing,
          message: 'Charging point ID must be non-empty.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'chargingPoints[$pointIndex].id',
        );
      } else if (!pointIds.add(point.id)) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.duplicateChargingPointId,
          message: 'Charging point ID "${point.id}" is duplicated.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'chargingPoints[$pointIndex].id',
        );
      }
      for (
        var connectorIndex = 0;
        connectorIndex < (point.connectors?.length ?? 0);
        connectorIndex++
      ) {
        addConnector(
          point.connectors![connectorIndex].id,
          'chargingPoints[$pointIndex].connectors[$connectorIndex].id',
        );
      }
    }

    for (
      var connectorIndex = 0;
      connectorIndex < (station.connectorSummaries?.length ?? 0);
      connectorIndex++
    ) {
      addConnector(
        station.connectorSummaries![connectorIndex].id,
        'connectorSummaries[$connectorIndex].id',
      );
    }
    return connectorIds;
  }

  void _validateEvidenceReferences(
    ChargingStationModel station,
    int index,
    Map<String, StationSourceRecordModel> sourcesById,
    Set<String> connectorIds,
    List<ChargingStationPublicationIssue> issues,
  ) {
    for (
      var evidenceIndex = 0;
      evidenceIndex < station.attributeEvidence.length;
      evidenceIndex++
    ) {
      final evidence = station.attributeEvidence[evidenceIndex];
      final knownAttribute = const {
        'coordinates',
        'infrastructure',
        'access',
        'connectorType',
        'connectorPower',
        'availability',
      }.contains(evidence.attribute);
      if (!knownAttribute) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code:
              ChargingStationPublicationIssueCode.unsupportedEvidenceAttribute,
          message: 'Evidence attribute "${evidence.attribute}" is unsupported.',
          stationIndex: index,
          stationId: station.id,
          attribute: evidence.attribute,
          sourceId: evidence.sourceId,
          connectorId: evidence.connectorId,
        );
      }
      if (evidence.attribute != 'coordinates' &&
          evidence.attribute != 'infrastructure') {
        _validateSourceReference(
          station,
          index,
          evidence.sourceId,
          evidence.attribute,
          sourcesById,
          issues,
        );
      }
      final connectorAttribute =
          evidence.attribute == 'connectorType' ||
          evidence.attribute == 'connectorPower';
      if (connectorAttribute != (evidence.connectorId != null)) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code:
              ChargingStationPublicationIssueCode.evidenceConnectorShapeInvalid,
          message:
              'Connector type or power evidence must reference a connector; '
              'station-level evidence must not.',
          stationIndex: index,
          stationId: station.id,
          attribute: evidence.attribute,
          sourceId: evidence.sourceId,
          connectorId: evidence.connectorId,
        );
      }
      final connectorId = evidence.connectorId;
      if (connectorId != null && !connectorIds.contains(connectorId)) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode
              .connectorEvidenceReferenceInvalid,
          message:
              'Evidence references an unknown connector ID "$connectorId".',
          stationIndex: index,
          stationId: station.id,
          attribute: evidence.attribute,
          sourceId: evidence.sourceId,
          connectorId: connectorId,
        );
      }
    }

    for (
      var observationIndex = 0;
      observationIndex < station.availabilityObservations.length;
      observationIndex++
    ) {
      final observation = station.availabilityObservations[observationIndex];
      _validateSourceReference(
        station,
        index,
        observation.sourceId,
        'availability',
        sourcesById,
        issues,
      );
      if (observation.connectorId != null &&
          !connectorIds.contains(observation.connectorId)) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode
              .connectorEvidenceReferenceInvalid,
          message:
              'Availability observation references an unknown connector ID '
              '"${observation.connectorId}".',
          stationIndex: index,
          stationId: station.id,
          attribute: 'availabilityObservations[$observationIndex]',
          sourceId: observation.sourceId,
          connectorId: observation.connectorId,
        );
      }
    }
  }

  void _validateCoordinates(
    ChargingStationModel station,
    int index,
    Map<String, StationSourceRecordModel> sourcesById,
    List<ChargingStationPublicationIssue> issues,
  ) {
    final evidence = station.attributeEvidence
        .where((item) => item.attribute == 'coordinates')
        .toList(growable: false);
    if (evidence.isEmpty) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.coordinateEvidenceMissing,
        message: 'Coordinate publication requires attribute-specific evidence.',
        stationIndex: index,
        stationId: station.id,
        attribute: 'coordinates',
      );
      return;
    }

    for (final item in evidence) {
      if (item.verifiedAt == null) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.blockingError,
          code:
              ChargingStationPublicationIssueCode.coordinateEvidenceDateMissing,
          message: 'Coordinate evidence requires its verification date.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'coordinates',
          sourceId: item.sourceId,
        );
      }
      if (item.coordinateValue == null ||
          item.coordinateValue!.latitude != station.latitude ||
          item.coordinateValue!.longitude != station.longitude) {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.coordinateEvidenceMismatch,
          message:
              'Coordinate evidence must match the station geometry exactly.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'coordinates',
          sourceId: item.sourceId,
        );
      }
      if (item.verificationStatus != 'verified') {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.blockingError,
          code:
              ChargingStationPublicationIssueCode.coordinateEvidenceNotVerified,
          message:
              'Coordinate evidence must be verified; found '
              '"${item.verificationStatus ?? 'missing'}".',
          stationIndex: index,
          stationId: station.id,
          attribute: 'coordinates',
          sourceId: item.sourceId,
        );
      }
      _validateSupportingSource(
        station,
        index,
        item.sourceId,
        'coordinates',
        sourcesById,
        issues,
      );
    }
  }

  void _validateInfrastructure(
    ChargingStationModel station,
    int index,
    Map<String, StationSourceRecordModel> sourcesById,
    List<ChargingStationPublicationIssue> issues,
  ) {
    if (station.infrastructureVerificationStatus != 'confirmed') {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.infrastructureNotConfirmed,
        message:
            'Charging infrastructure must be confirmed; found '
            '"${station.infrastructureVerificationStatus ?? 'missing'}".',
        stationIndex: index,
        stationId: station.id,
        attribute: 'infrastructure',
      );
    }
    if (station.infrastructureVerificationAt == null) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode
            .infrastructureVerificationDateMissing,
        message: 'Confirmed infrastructure requires a verification date.',
        stationIndex: index,
        stationId: station.id,
        attribute: 'infrastructure',
      );
    }

    final evidence = station.attributeEvidence
        .where((item) => item.attribute == 'infrastructure')
        .toList(growable: false);
    if (evidence.isEmpty) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.infrastructureEvidenceMissing,
        message:
            'Confirmed infrastructure requires attribute-specific evidence.',
        stationIndex: index,
        stationId: station.id,
        attribute: 'infrastructure',
      );
      return;
    }
    for (final item in evidence) {
      if (item.verificationStatus != 'verified') {
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.blockingError,
          code: ChargingStationPublicationIssueCode
              .infrastructureEvidenceNotVerified,
          message:
              'Infrastructure evidence must be verified; found '
              '"${item.verificationStatus ?? 'missing'}".',
          stationIndex: index,
          stationId: station.id,
          attribute: 'infrastructure',
          sourceId: item.sourceId,
        );
      }
      _validateSupportingSource(
        station,
        index,
        item.sourceId,
        'infrastructure',
        sourcesById,
        issues,
      );
    }
  }

  void _validateSupportingSource(
    ChargingStationModel station,
    int index,
    String sourceId,
    String attribute,
    Map<String, StationSourceRecordModel> sourcesById,
    List<ChargingStationPublicationIssue> issues,
  ) {
    final source = sourcesById[sourceId];
    if (source == null) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.integrityProblem,
        code: ChargingStationPublicationIssueCode.evidenceSourceMissing,
        message:
            'Required $attribute evidence references unknown source "$sourceId".',
        stationIndex: index,
        stationId: station.id,
        attribute: attribute,
        sourceId: sourceId,
      );
      return;
    }
    if (_blank(source.sourceName)) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.sourceNameMissing,
        message: 'A source backing $attribute evidence requires a name.',
        stationIndex: index,
        stationId: station.id,
        attribute: attribute,
        sourceId: sourceId,
      );
    }
    if (!_hasSourceReference(source)) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.sourceReferenceMissing,
        message:
            'A source backing $attribute evidence requires an external '
            'identifier or an absolute HTTP(S) URL.',
        stationIndex: index,
        stationId: station.id,
        attribute: attribute,
        sourceId: sourceId,
      );
    }
    if (source.verificationStatus != 'verified') {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.sourceNotVerified,
        message:
            'Source "$sourceId" backing $attribute evidence must be verified; '
            'found "${source.verificationStatus ?? 'missing'}".',
        stationIndex: index,
        stationId: station.id,
        attribute: attribute,
        sourceId: sourceId,
      );
    }
    if (source.verificationStatus == 'verified' &&
        source.lastVerifiedAt == null) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.blockingError,
        code: ChargingStationPublicationIssueCode.sourceVerificationDateMissing,
        message: 'A verified source requires its verification date.',
        stationIndex: index,
        stationId: station.id,
        attribute: attribute,
        sourceId: sourceId,
      );
    }
  }

  void _validateSourceReference(
    ChargingStationModel station,
    int index,
    String sourceId,
    String attribute,
    Map<String, StationSourceRecordModel> sourcesById,
    List<ChargingStationPublicationIssue> issues,
  ) {
    if (_blank(sourceId) || !sourcesById.containsKey(sourceId)) {
      _add(
        issues,
        category: ChargingStationPublicationIssueCategory.integrityProblem,
        code: ChargingStationPublicationIssueCode.evidenceSourceMissing,
        message: 'Evidence references an unknown or blank source ID.',
        stationIndex: index,
        stationId: station.id,
        attribute: attribute,
        sourceId: sourceId,
      );
    }
  }

  void _validateAccess(
    ChargingStationModel station,
    int index,
    List<ChargingStationPublicationIssue> issues,
  ) {
    switch (station.accessType ?? 'unknown') {
      case 'public':
        return;
      case 'customersOnly':
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.warning,
          code: ChargingStationPublicationIssueCode.customersOnlyAccess,
          message:
              'Access is limited to customers; do not present this station as '
              'public access.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'access',
        );
        break;
      case 'unknown':
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.warning,
          code: ChargingStationPublicationIssueCode.unknownAccess,
          message: 'Access is unknown; do not infer or present public access.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'access',
        );
        break;
      default:
        _add(
          issues,
          category: ChargingStationPublicationIssueCategory.integrityProblem,
          code: ChargingStationPublicationIssueCode.unsupportedAccessType,
          message: 'Access type "${station.accessType}" is unsupported.',
          stationIndex: index,
          stationId: station.id,
          attribute: 'access',
        );
    }
  }

  void _add(
    List<ChargingStationPublicationIssue> issues, {
    required ChargingStationPublicationIssueCategory category,
    required ChargingStationPublicationIssueCode code,
    required String message,
    required int stationIndex,
    required String? stationId,
    String? attribute,
    String? sourceId,
    String? connectorId,
  }) {
    issues.add(
      ChargingStationPublicationIssue(
        category: category,
        code: code,
        message: message,
        stationIndex: stationIndex,
        stationId: stationId,
        attribute: attribute,
        sourceId: sourceId,
        connectorId: connectorId,
      ),
    );
  }

  bool _blank(String? value) => value == null || value.trim().isEmpty;

  bool _hasSourceReference(StationSourceRecordModel source) {
    if (!_blank(source.externalId)) return true;
    if (_blank(source.url)) return false;
    final uri = Uri.tryParse(source.url!.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  String? _normalizeText(String? value) => _blank(value)
      ? null
      : value!.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
}
