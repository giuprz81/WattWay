import '../../domain/entities/charging_point.dart';
import '../../domain/entities/charging_availability_observation.dart';
import '../../domain/entities/charging_establishment_type.dart';
import '../../domain/entities/charging_station.dart';
import '../../domain/entities/charging_station_access_type.dart';
import '../../domain/entities/connector_type.dart';
import '../../domain/entities/geo_coordinate.dart';
import '../../domain/entities/infrastructure_verification_status.dart';
import '../../domain/entities/station_attribute_evidence.dart';
import '../../domain/entities/station_connector.dart';
import '../../domain/entities/station_source_record.dart';
import 'charging_station_data_format_exception.dart';
import 'charging_station_model.dart';

class ChargingStationModelMapper {
  const ChargingStationModelMapper();

  ChargingStation toDomain(ChargingStationModel model) {
    try {
      final infrastructureVerification = _infrastructureVerification(model);
      final coordinates = _coordinate(model);
      for (var index = 0; index < model.attributeEvidence.length; index++) {
        final evidence = model.attributeEvidence[index];
        if (evidence.attribute == 'coordinates' &&
            evidence.coordinateValue != coordinates) {
          throw ChargingStationDataFormatException(
            errorType: ChargingStationDataErrorType.invalidField,
            fieldPath:
                'features.properties.attributeEvidence[$index].coordinateValue',
            featureId: model.id,
            message:
                'Coordinate evidence must match the feature geometry exactly.',
          );
        }
      }
      final sourcesById = <String, StationSourceRecord>{};
      final sources = <StationSourceRecord>[];
      for (final sourceModel in model.sources) {
        final source = _sourceToDomain(sourceModel);
        sources.add(source);
        final sourceId = sourceModel.id;
        if (sourceId != null) {
          if (sourcesById.containsKey(sourceId)) {
            throw ChargingStationDataFormatException(
              errorType: ChargingStationDataErrorType.duplicateId,
              fieldPath: 'features.properties.sources.id',
              featureId: model.id,
              message: 'Duplicate source ID "$sourceId" within station.',
            );
          }
          sourcesById[sourceId] = source;
        }
      }

      final connectorsByModel =
          Map<StationConnectorModel, StationConnector>.identity();
      final connectorsById = <String, StationConnector>{};
      void addConnector(StationConnectorModel connectorModel) {
        final connector = _connectorToDomain(connectorModel);
        connectorsByModel[connectorModel] = connector;
        final connectorId = connectorModel.id;
        if (connectorId != null) {
          if (connectorsById.containsKey(connectorId)) {
            throw ChargingStationDataFormatException(
              errorType: ChargingStationDataErrorType.duplicateId,
              fieldPath: 'features.properties.connectors.id',
              featureId: model.id,
              message: 'Duplicate connector ID "$connectorId" within station.',
            );
          }
          connectorsById[connectorId] = connector;
        }
      }

      for (final connector in model.connectorSummaries ?? const []) {
        addConnector(connector);
      }
      for (final point in model.chargingPoints ?? const []) {
        for (final connector in point.connectors ?? const []) {
          addConnector(connector);
        }
      }

      final attributeEvidence = model.attributeEvidence
          .map(
            (evidence) =>
                _attributeEvidenceToDomain(evidence, sourcesById: sourcesById),
          )
          .toList(growable: false);
      final availabilityObservations = model.availabilityObservations
          .map(
            (observation) => _availabilityObservationToDomain(
              observation,
              sourcesById: sourcesById,
            ),
          )
          .toList(growable: false);

      return ChargingStation(
        id: model.id,
        name: model.name,
        establishmentType: _establishmentType(model),
        accessType: _accessType(model),
        operatorName: model.operatorName,
        address: model.address,
        city: model.city,
        province: model.province,
        countryCode: model.countryCode,
        coordinates: coordinates,
        openingHours: model.openingHours,
        accessConditions: model.accessConditions,
        additionalDetails: model.additionalDetails,
        chargingPoints: model.chargingPoints
            ?.map(
              (point) =>
                  _pointToDomain(point, connectorsByModel: connectorsByModel),
            )
            .toList(growable: false),
        connectorSummaries: model.connectorSummaries
            ?.map((connector) => connectorsByModel[connector]!)
            .toList(growable: false),
        availabilityObservations: availabilityObservations,
        connectorInformationCompleteness: _completeness(
          model.connectorInformationCompleteness,
        ),
        sources: sources,
        verificationStatus: _verificationStatus(
          model.verificationStatus,
          fieldPath: 'features.properties.verificationStatus',
        ),
        lastVerifiedAt: model.lastVerifiedAt,
        infrastructureVerificationStatus: infrastructureVerification.status,
        infrastructureVerificationAt: infrastructureVerification.verifiedAt,
        attributeEvidence: attributeEvidence,
      );
    } on ChargingStationDataFormatException catch (error) {
      throw error.withFeatureId(model.id);
    } on ArgumentError catch (error, stackTrace) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidDomainValue,
        fieldPath: 'features.properties',
        featureId: model.id,
        message: 'Invalid properties for station "${model.id}".',
        cause: error,
        causeStackTrace: stackTrace,
      );
    }
  }

  ChargingEstablishmentType? _establishmentType(ChargingStationModel model) {
    final value = model.establishmentType;
    if (value == null) return null;
    for (final type in ChargingEstablishmentType.values) {
      if (type.name == value) return type;
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: 'features.properties.establishmentType',
      featureId: model.id,
      message: 'Unknown establishment type value.',
    );
  }

  ChargingStationAccessType _accessType(ChargingStationModel model) {
    final value =
        model.accessType ??
        (model.publicAccessConfirmed == true ? 'public' : 'unknown');
    for (final type in ChargingStationAccessType.values) {
      if (type.name == value) return type;
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: 'features.properties.accessType',
      featureId: model.id,
      message: 'Unknown access type value.',
    );
  }

  ({InfrastructureVerificationStatus status, DateTime? verifiedAt})
  _infrastructureVerification(ChargingStationModel model) {
    final value = model.infrastructureVerificationStatus ?? 'pending';
    InfrastructureVerificationStatus? status;
    for (final candidate in InfrastructureVerificationStatus.values) {
      if (candidate.name == value) {
        status = candidate;
        break;
      }
    }
    if (status == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: 'features.properties.infrastructureVerificationStatus',
        featureId: model.id,
        message: 'Unknown infrastructure verification status value.',
      );
    }

    final verifiedAt = model.infrastructureVerificationAt;
    if (status == InfrastructureVerificationStatus.pending &&
        verifiedAt != null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: 'features.properties.infrastructureVerificationAt',
        featureId: model.id,
        message: 'Pending infrastructure verification must not have a date.',
      );
    }
    if (status != InfrastructureVerificationStatus.pending &&
        verifiedAt == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: 'features.properties.infrastructureVerificationAt',
        featureId: model.id,
        message: 'Resolved infrastructure verification requires a date.',
      );
    }
    return (status: status, verifiedAt: verifiedAt);
  }

  GeoCoordinate _coordinate(ChargingStationModel model) {
    try {
      return GeoCoordinate(
        longitude: model.longitude,
        latitude: model.latitude,
      );
    } on ArgumentError catch (error, stackTrace) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidDomainValue,
        fieldPath: 'features.geometry.coordinates',
        featureId: model.id,
        message: 'Invalid coordinates for station "${model.id}".',
        cause: error,
        causeStackTrace: stackTrace,
      );
    }
  }

  ChargingPoint _pointToDomain(
    ChargingPointModel model, {
    required Map<StationConnectorModel, StationConnector> connectorsByModel,
  }) => ChargingPoint(
    id: model.id,
    sourceId: model.sourceId,
    availability: _legacyAvailability(
      model.availability,
      fieldPath: 'features.properties.chargingPoints.availability',
    ),
    availabilityObservedAt: model.availabilityObservedAt,
    connectors: model.connectors
        ?.map((connector) => connectorsByModel[connector]!)
        .toList(growable: false),
  );

  StationConnector _connectorToDomain(StationConnectorModel model) {
    final type = _connectorType(model.type);
    return StationConnector(
      id: model.id,
      type: type,
      sourceTypeLabel:
          model.sourceTypeLabel ??
          (model.type != null && type == null ? model.type : null),
      maxPowerKw: model.maxPowerKw,
      quantity: model.quantity,
      availability: _legacyAvailability(
        model.availability,
        fieldPath: 'features.properties.connectors.availability',
      ),
      availabilityObservedAt: model.availabilityObservedAt,
    );
  }

  StationSourceRecord _sourceToDomain(StationSourceRecordModel model) =>
      StationSourceRecord(
        sourceName: model.sourceName,
        externalId: model.externalId,
        url: model.url,
        licenseReference: model.licenseReference,
        sourceUpdatedAt: model.sourceUpdatedAt,
        importedAt: model.importedAt,
        lastVerifiedAt: model.lastVerifiedAt,
        verificationStatus: _verificationStatus(
          model.verificationStatus,
          fieldPath: 'features.properties.sources.verificationStatus',
        ),
      );

  StationAttributeEvidence _attributeEvidenceToDomain(
    StationAttributeEvidenceModel model, {
    required Map<String, StationSourceRecord> sourcesById,
  }) {
    final source = sourcesById[model.sourceId];
    if (source == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: 'features.properties.attributeEvidence.sourceId',
        message: 'Evidence references an unknown source ID.',
      );
    }
    return StationAttributeEvidence(
      attribute: _stationAttribute(model.attribute),
      sourceRecord: source,
      verificationStatus: _verificationStatus(
        model.verificationStatus,
        fieldPath: 'features.properties.attributeEvidence.verificationStatus',
      ),
      verifiedAt: model.verifiedAt,
      coordinateValue: model.coordinateValue,
      connectorId: model.connectorId,
    );
  }

  ChargingAvailabilityObservation _availabilityObservationToDomain(
    ChargingAvailabilityObservationModel model, {
    required Map<String, StationSourceRecord> sourcesById,
  }) {
    final source = sourcesById[model.sourceId];
    if (source == null) {
      throw ChargingStationDataFormatException(
        errorType: ChargingStationDataErrorType.invalidField,
        fieldPath: 'features.properties.availabilityObservations.sourceId',
        message: 'Availability observation references an unknown source ID.',
      );
    }
    return ChargingAvailabilityObservation(
      availability: _availability(model.availability),
      observedAt: model.observedAt,
      sourceRecord: source,
      verificationStatus: _verificationStatus(
        model.verificationStatus,
        fieldPath:
            'features.properties.availabilityObservations.verificationStatus',
      ),
      connectorId: model.connectorId,
    );
  }

  StationAttribute _stationAttribute(String value) {
    for (final attribute in StationAttribute.values) {
      if (attribute.name == value) return attribute;
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: 'features.properties.attributeEvidence.attribute',
      message: 'Unknown station attribute value.',
    );
  }

  ConnectorAvailability _availability(String value) {
    for (final availability in ConnectorAvailability.values) {
      if (availability.name == value &&
          availability != ConnectorAvailability.unknown) {
        return availability;
      }
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: 'features.properties.availabilityObservations.availability',
      message: 'Unknown or non-observational availability value.',
    );
  }

  ConnectorAvailability _legacyAvailability(
    String? value, {
    required String fieldPath,
  }) {
    if (value == null) return ConnectorAvailability.unknown;
    for (final availability in ConnectorAvailability.values) {
      if (availability.name == value) return availability;
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: fieldPath,
      message: 'Unknown legacy availability value.',
    );
  }

  ConnectorType? _connectorType(String? value) {
    if (value == null) return null;
    for (final connector in ConnectorType.values) {
      if (connector.name == value) return connector;
    }
    return null;
  }

  ConnectorInformationCompleteness _completeness(String? value) {
    if (value == null) return ConnectorInformationCompleteness.unknown;
    for (final completeness in ConnectorInformationCompleteness.values) {
      if (completeness.name == value) return completeness;
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: 'features.properties.connectorInformationCompleteness',
      featureId: null,
      message: 'Unknown connector information completeness value.',
    );
  }

  StationVerificationStatus _verificationStatus(
    String? value, {
    required String fieldPath,
  }) {
    if (value == null) return StationVerificationStatus.unverified;
    for (final status in StationVerificationStatus.values) {
      if (status.name == value) return status;
    }
    throw ChargingStationDataFormatException(
      errorType: ChargingStationDataErrorType.invalidField,
      fieldPath: fieldPath,
      message: 'Unknown verification status value.',
    );
  }
}
