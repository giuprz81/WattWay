import 'package:flutter_test/flutter_test.dart';
import 'package:wattway/data/models/charging_station_model.dart';
import 'package:wattway/data/validators/charging_station_catalog_publication_validator.dart';
import 'package:wattway/domain/entities/geo_coordinate.dart';

void main() {
  const validator = ChargingStationCatalogPublicationValidator();

  test('accepts a catalog entry meeting the publication requirements', () {
    final report = validator.validate([_station()]);

    expect(report.isPublishable, isTrue);
    expect(report.blockingErrors, isEmpty);
    expect(report.integrityProblems, isEmpty);
    expect(report.warnings, isEmpty);
    expect(
      report.limitations.any((item) => item.contains('geographic boundary')),
      isTrue,
    );
  });

  test('reports that empty-catalog usefulness has no defined threshold', () {
    final report = validator.validate(const <ChargingStationModel>[]);

    expect(report.issues, isEmpty);
    expect(report.isPublishable, isTrue);
    expect(
      report.limitations.any(
        (item) => item.contains('No minimum catalog size'),
      ),
      isTrue,
    );
  });

  test('rejects an empty station identifier', () {
    final report = validator.validate([_station(id: '  ')]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.emptyStationId),
    );
  });

  test('reports duplicate station identifiers as an integrity problem', () {
    final report = validator.validate([
      _station(id: 'same-id'),
      _station(id: 'same-id'),
    ]);

    expect(report.isPublishable, isFalse);
    expect(
      report.integrityProblems.single.code,
      ChargingStationPublicationIssueCode.duplicateStationId,
    );
    expect(report.integrityProblems.single.stationIndex, 1);
    expect(report.integrityProblems.single.stationId, 'same-id');
  });

  test('reports duplicate source identifiers as an integrity problem', () {
    final report = validator.validate([
      _station(
        sources: [
          _source(id: 'duplicate'),
          _source(id: 'duplicate'),
        ],
        attributeEvidence: [
          _coordinateEvidence(sourceId: 'duplicate'),
          _infrastructureEvidence(sourceId: 'duplicate'),
        ],
      ),
    ]);

    expect(
      report.integrityProblems.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.duplicateSourceId),
    );
  });

  test('reports duplicate charging point identifiers', () {
    final report = validator.validate([
      _station(
        chargingPoints: const [
          ChargingPointModel(id: 'point-1'),
          ChargingPointModel(id: 'point-1'),
        ],
      ),
    ]);

    expect(
      report.integrityProblems.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.duplicateChargingPointId),
    );
  });

  test('reports duplicate physical connector identifiers', () {
    final report = validator.validate([
      _station(
        chargingPoints: const [
          ChargingPointModel(
            id: 'point-1',
            connectors: [
              StationConnectorModel(id: 'connector-1'),
              StationConnectorModel(id: 'connector-1'),
            ],
          ),
        ],
      ),
    ]);

    expect(
      report.integrityProblems.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.duplicateConnectorId),
    );
  });

  test('reports connector evidence that references no known connector', () {
    final report = validator.validate([
      _station(
        attributeEvidence: [
          _coordinateEvidence(),
          _infrastructureEvidence(),
          const StationAttributeEvidenceModel(
            attribute: 'connectorPower',
            sourceId: 'operator-source',
            connectorId: 'missing-connector',
            verificationStatus: 'verified',
          ),
        ],
      ),
    ]);

    expect(
      report.integrityProblems.map((issue) => issue.code),
      contains(
        ChargingStationPublicationIssueCode.connectorEvidenceReferenceInvalid,
      ),
    );
  });

  test('rejects coordinates outside WGS84 ranges', () {
    final report = validator.validate([_station(latitude: 91)]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.invalidCoordinates),
    );
  });

  test('requires coordinate evidence', () {
    final report = validator.validate([_station(attributeEvidence: const [])]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.coordinateEvidenceMissing),
    );
  });

  test('rejects coordinate evidence that is not verified', () {
    final report = validator.validate([
      _station(
        attributeEvidence: [
          _coordinateEvidence(status: 'unverified'),
          _infrastructureEvidence(),
        ],
      ),
    ]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(
        ChargingStationPublicationIssueCode.coordinateEvidenceNotVerified,
      ),
    );
  });

  test('requires a verification date on coordinate evidence', () {
    final report = validator.validate([
      _station(
        attributeEvidence: [
          _coordinateEvidence(includeDate: false),
          _infrastructureEvidence(),
        ],
      ),
    ]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(
        ChargingStationPublicationIssueCode.coordinateEvidenceDateMissing,
      ),
    );
  });

  test('requires the coordinate evidence source to be verified', () {
    final report = validator.validate([
      _station(sources: [_source(status: 'disputed')]),
    ]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.sourceNotVerified),
    );
    expect(
      report.blockingErrors
          .singleWhere(
            (issue) =>
                issue.code ==
                    ChargingStationPublicationIssueCode.sourceNotVerified &&
                issue.attribute == 'coordinates',
          )
          .attribute,
      'coordinates',
    );
  });

  test('rejects coordinate evidence linked to an unverified source', () {
    final report = validator.validate([
      _station(sources: [_source(status: 'stale')]),
    ]);

    expect(
      report.blockingErrors.any(
        (issue) =>
            issue.code == ChargingStationPublicationIssueCode.sourceNotVerified,
      ),
      isTrue,
    );
  });

  test('rejects coordinate evidence for a different exact coordinate pair', () {
    final report = validator.validate([
      _station(
        attributeEvidence: [
          _coordinateEvidence(
            coordinateValue: GeoCoordinate(latitude: -0.21, longitude: -78.5),
          ),
          _infrastructureEvidence(),
        ],
      ),
    ]);

    expect(
      report.integrityProblems.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.coordinateEvidenceMismatch),
    );
  });

  test('requires confirmed infrastructure', () {
    final report = validator.validate([
      _station(
        infrastructureStatus: 'pending',
        includeInfrastructureDate: false,
      ),
    ]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.infrastructureNotConfirmed),
    );
    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(
        ChargingStationPublicationIssueCode
            .infrastructureVerificationDateMissing,
      ),
    );
  });

  test(
    'confirmed infrastructure still requires attribute-specific evidence',
    () {
      final report = validator.validate([
        _station(attributeEvidence: [_coordinateEvidence()]),
      ]);

      expect(
        report.blockingErrors.map((issue) => issue.code),
        contains(
          ChargingStationPublicationIssueCode.infrastructureEvidenceMissing,
        ),
      );
    },
  );

  test('rejects infrastructure evidence that is not verified', () {
    final report = validator.validate([
      _station(
        attributeEvidence: [
          _coordinateEvidence(),
          _infrastructureEvidence(status: 'unverified'),
        ],
      ),
    ]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(
        ChargingStationPublicationIssueCode.infrastructureEvidenceNotVerified,
      ),
    );
  });

  test('requires the country code to be Ecuador', () {
    final report = validator.validate([_station(countryCode: 'CO')]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.countryNotEcuador),
    );
  });

  test(
    'checks declared city only and does not infer Quito from coordinates',
    () {
      final report = validator.validate([_station(city: 'Cuenca')]);

      expect(
        report.blockingErrors.map((issue) => issue.code),
        contains(ChargingStationPublicationIssueCode.cityNotQuito),
      );
      expect(
        report.limitations.any(
          (item) => item.contains('coordinates are not used'),
        ),
        isTrue,
      );
    },
  );

  test('customers-only access remains publishable with a visible warning', () {
    final report = validator.validate([_station(accessType: 'customersOnly')]);

    expect(report.isPublishable, isTrue);
    expect(
      report.warnings.single.code,
      ChargingStationPublicationIssueCode.customersOnlyAccess,
    );
    expect(
      report.warnings.single.message,
      contains('not present this station as'),
    );
  });

  test('unknown access remains unknown and is never inferred as public', () {
    final station = _station(accessType: 'unknown');
    final report = validator.validate([station]);

    expect(report.isPublishable, isTrue);
    expect(
      report.warnings.single.code,
      ChargingStationPublicationIssueCode.unknownAccess,
    );
    expect(report.warnings.single.message, contains('do not infer'));
    expect(station.accessType, 'unknown');
  });

  test(
    'unknown availability does not block publication or become available',
    () {
      final station = _station(
        chargingPoints: const [
          ChargingPointModel(
            id: 'point-1',
            sourceId: 'opaque-source-point',
            availability: 'unknown',
          ),
        ],
      );
      final report = validator.validate([station]);

      expect(report.isPublishable, isTrue);
      expect(station.chargingPoints!.single.availability, 'unknown');
      expect(station.chargingPoints!.single.sourceId, 'opaque-source-point');
    },
  );

  test('aggregates independent publication and integrity problems', () {
    final report = validator.validate([
      _station(
        id: '',
        city: null,
        countryCode: 'US',
        latitude: double.nan,
        infrastructureStatus: 'pending',
        includeInfrastructureDate: false,
        attributeEvidence: const [],
        accessType: 'unknown',
      ),
    ]);

    final codes = report.issues.map((issue) => issue.code).toSet();
    expect(report.isPublishable, isFalse);
    expect(codes, contains(ChargingStationPublicationIssueCode.emptyStationId));
    expect(codes, contains(ChargingStationPublicationIssueCode.cityMissing));
    expect(
      codes,
      contains(ChargingStationPublicationIssueCode.countryNotEcuador),
    );
    expect(
      codes,
      contains(ChargingStationPublicationIssueCode.invalidCoordinates),
    );
    expect(
      codes,
      contains(ChargingStationPublicationIssueCode.coordinateEvidenceMissing),
    );
    expect(
      codes,
      contains(ChargingStationPublicationIssueCode.infrastructureNotConfirmed),
    );
    expect(
      codes,
      contains(
        ChargingStationPublicationIssueCode.infrastructureEvidenceMissing,
      ),
    );
    expect(codes, contains(ChargingStationPublicationIssueCode.unknownAccess));
  });

  test('validates source identity, reference and verification date', () {
    final report = validator.validate([
      _station(
        sources: [
          _source(
            id: 'operator',
            externalId: null,
            url: null,
            includeVerificationDate: false,
          ),
        ],
        attributeEvidence: [
          _coordinateEvidence(sourceId: 'operator'),
          _infrastructureEvidence(sourceId: 'operator'),
        ],
      ),
    ]);

    final codes = report.issues.map((issue) => issue.code).toSet();
    expect(
      codes,
      contains(ChargingStationPublicationIssueCode.sourceReferenceMissing),
    );
    expect(
      codes,
      contains(
        ChargingStationPublicationIssueCode.sourceVerificationDateMissing,
      ),
    );
  });

  test('requires an external identifier or a usable HTTP(S) source URL', () {
    final report = validator.validate([
      _station(sources: [_source(externalId: null, url: 'not a URL')]),
    ]);

    expect(
      report.blockingErrors.map((issue) => issue.code),
      contains(ChargingStationPublicationIssueCode.sourceReferenceMissing),
    );
  });

  test('does not apply an unapproved maximum source age', () {
    final oldVerifiedAt = DateTime.utc(2001, 1, 1);
    final report = validator.validate([
      _station(
        sources: [
          _source(verifiedAt: oldVerifiedAt, importedAt: oldVerifiedAt),
        ],
        infrastructureDate: oldVerifiedAt,
        attributeEvidence: [
          _coordinateEvidence(evidenceDate: oldVerifiedAt),
          _infrastructureEvidence(evidenceDate: oldVerifiedAt),
        ],
      ),
    ]);

    expect(report.isPublishable, isTrue);
  });

  test('reports broken evidence source references as integrity issues', () {
    final report = validator.validate([
      _station(
        attributeEvidence: [
          _coordinateEvidence(sourceId: 'does-not-exist'),
          _infrastructureEvidence(),
        ],
      ),
    ]);

    expect(
      report.integrityProblems.any(
        (issue) =>
            issue.code ==
            ChargingStationPublicationIssueCode.evidenceSourceMissing,
      ),
      isTrue,
    );
  });

  test(
    'does not interpret charging point sourceId as catalog source reference',
    () {
      final report = validator.validate([
        _station(
          chargingPoints: const [
            ChargingPointModel(id: 'point-1', sourceId: 'external-point-id'),
          ],
        ),
      ]);

      expect(report.isPublishable, isTrue);
      expect(report.integrityProblems, isEmpty);
    },
  );
}

final DateTime _verifiedAt = DateTime.utc(2026, 12, 3, 12);

ChargingStationModel _station({
  String id = 'quito-station-1',
  String? name = 'Quito charging site',
  String? city = 'Quito',
  String countryCode = 'EC',
  double latitude = -0.2,
  double longitude = -78.5,
  String? accessType = 'public',
  String? infrastructureStatus = 'confirmed',
  DateTime? infrastructureDate,
  bool includeInfrastructureDate = true,
  List<StationSourceRecordModel>? sources,
  List<StationAttributeEvidenceModel>? attributeEvidence,
  List<ChargingPointModel>? chargingPoints,
  List<StationConnectorModel>? connectorSummaries,
  List<ChargingAvailabilityObservationModel> availabilityObservations =
      const [],
}) => ChargingStationModel(
  id: id,
  longitude: longitude,
  latitude: latitude,
  countryCode: countryCode,
  sources: sources ?? [_source()],
  publicAccessConfirmed: null,
  name: name,
  accessType: accessType,
  accessTypeWasExplicit: true,
  city: city,
  infrastructureVerificationStatus: infrastructureStatus,
  infrastructureVerificationAt: includeInfrastructureDate
      ? (infrastructureDate ?? _verifiedAt)
      : null,
  chargingPoints: chargingPoints,
  connectorSummaries: connectorSummaries,
  attributeEvidence:
      attributeEvidence ?? [_coordinateEvidence(), _infrastructureEvidence()],
  availabilityObservations: availabilityObservations,
);

StationSourceRecordModel _source({
  String? id = 'operator-source',
  String sourceName = 'Verified operator',
  String? externalId = 'source-site-1',
  String? url = 'https://operator.example/stations/1',
  String? status = 'verified',
  DateTime? verifiedAt,
  bool includeVerificationDate = true,
  DateTime? importedAt,
}) => StationSourceRecordModel(
  id: id,
  sourceName: sourceName,
  externalId: externalId,
  url: url,
  importedAt: importedAt ?? _verifiedAt,
  lastVerifiedAt: includeVerificationDate ? (verifiedAt ?? _verifiedAt) : null,
  verificationStatus: status,
);

StationAttributeEvidenceModel _coordinateEvidence({
  String sourceId = 'operator-source',
  String? status = 'verified',
  DateTime? evidenceDate,
  bool includeDate = true,
  GeoCoordinate? coordinateValue,
}) => StationAttributeEvidenceModel(
  attribute: 'coordinates',
  sourceId: sourceId,
  verificationStatus: status,
  verifiedAt: includeDate ? (evidenceDate ?? _verifiedAt) : null,
  coordinateValue:
      coordinateValue ?? GeoCoordinate(latitude: -0.2, longitude: -78.5),
);

StationAttributeEvidenceModel _infrastructureEvidence({
  String sourceId = 'operator-source',
  String? status = 'verified',
  DateTime? evidenceDate,
  bool includeDate = true,
}) => StationAttributeEvidenceModel(
  attribute: 'infrastructure',
  sourceId: sourceId,
  verificationStatus: status,
  verifiedAt: includeDate ? (evidenceDate ?? _verifiedAt) : null,
);
