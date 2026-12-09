import 'dart:convert';
import 'dart:math' as math;

import '../../domain/entities/charging_point.dart';
import '../../domain/entities/charging_establishment_type.dart';
import '../../domain/entities/charging_station.dart';
import '../../domain/entities/charging_station_access_type.dart';
import '../../domain/entities/charging_station_search_criteria.dart';
import '../../domain/entities/charging_station_search_result.dart';
import '../../domain/entities/connector_type.dart';
import '../../domain/entities/geo_coordinate.dart';
import '../../domain/entities/station_connector.dart';
import '../../domain/repositories/charging_station_repository.dart';
import '../../domain/services/geodesic_distance_calculator.dart';
import '../datasources/charging_station_asset_data_source.dart';
import '../models/charging_station_catalog_model.dart';
import '../models/charging_station_data_format_exception.dart';
import '../models/charging_station_model.dart';
import '../models/charging_station_model_mapper.dart';
import 'charging_station_catalog_diagnostic.dart';

class LocalChargingStationRepository implements ChargingStationRepository {
  LocalChargingStationRepository(
    this._dataSource, [
    this._mapper = const ChargingStationModelMapper(),
    this._diagnosticReporter,
    this._distanceCalculator = const GeodesicDistanceCalculator(),
  ]);

  static const _cursorFormatVersion = 2;

  final ChargingStationAssetDataSource _dataSource;
  final ChargingStationModelMapper _mapper;
  final ChargingStationCatalogDiagnosticReporter? _diagnosticReporter;
  final GeodesicDistanceCalculator _distanceCalculator;
  Future<_LoadedCatalog>? _catalogFuture;
  final List<ChargingStationCatalogDiagnostic> _diagnostics = [];

  /// Most recent internal catalog diagnostic, including non-fatal warnings.
  ///
  /// The semantic repository exception remains the only failure exposed to
  /// Domain and Presentation.
  ChargingStationCatalogDiagnostic? get lastDiagnostic =>
      _diagnostics.isEmpty ? null : _diagnostics.last;

  List<ChargingStationCatalogDiagnostic> get diagnostics =>
      List.unmodifiable(_diagnostics);

  @override
  Future<ChargingStationSearchResult> search(
    ChargingStationSearchCriteria criteria,
  ) async {
    try {
      final catalog = await _loadCatalog();
      final matches =
          catalog.stations
              .where((station) => _matchesArea(station, criteria.area))
              .where(
                (station) => _matchesEstablishmentTypes(
                  station,
                  criteria.establishmentTypes,
                ),
              )
              .where(
                (station) => _matchesAccessTypes(station, criteria.accessTypes),
              )
              .where(
                (station) =>
                    _matchesConnectors(station, criteria.connectorTypes),
              )
              .toList(growable: false)
            ..sort((first, second) => first.id.compareTo(second.id));
      final offset = _decodeCursor(
        criteria.cursor,
        catalogVersion: catalog.version,
        criteriaKey: _criteriaKey(criteria),
        pageSize: criteria.pageSize,
        matchCount: matches.length,
      );
      final end = math.min(offset + criteria.pageSize, matches.length).toInt();
      final nextCursor = end < matches.length
          ? _encodeCursor(catalog.version, _criteriaKey(criteria), end)
          : null;
      return ChargingStationSearchResult(
        stations: matches.sublist(offset, end),
        nextCursor: nextCursor,
      );
    } on ChargingStationRepositoryException {
      rethrow;
    } catch (error, stackTrace) {
      throw _translateFailure(error, stackTrace);
    }
  }

  @override
  Future<ChargingStation?> findById(String id) async {
    if (id.trim().isEmpty) {
      throw const ChargingStationRepositoryException(
        ChargingStationRepositoryFailure.invalidCriteria,
      );
    }
    try {
      final catalog = await _loadCatalog();
      for (final station in catalog.stations) {
        if (station.id == id) return station;
      }
      return null;
    } on ChargingStationRepositoryException {
      rethrow;
    } catch (error, stackTrace) {
      throw _translateFailure(error, stackTrace);
    }
  }

  Future<_LoadedCatalog> _loadCatalog() {
    final cached = _catalogFuture;
    if (cached != null) return cached;

    late final Future<_LoadedCatalog> loading;
    loading = _readAndMapCatalog().then(
      (catalog) => catalog,
      onError: (Object error, StackTrace stackTrace) {
        // Keep successful catalogs cached, but let a later query retry a
        // failed read or parse. Only clear this Future if it is still current.
        if (identical(_catalogFuture, loading)) _catalogFuture = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _catalogFuture = loading;
    return loading;
  }

  Future<_LoadedCatalog> _readAndMapCatalog() async {
    final source = await _dataSource.loadCatalog();
    final catalog = ChargingStationCatalogModel.decode(source);
    final stations = <ChargingStation>[];
    for (final model in catalog.features) {
      _reportLegacyAccessConflict(model);
      // Map every record first so malformed coordinates or provenance cannot
      // disappear silently because of access or search filters.
      late final ChargingStation station;
      try {
        station = _mapper.toDomain(model);
      } on ChargingStationDataFormatException catch (error) {
        throw error.withFeatureId(model.id);
      }
      stations.add(station);
    }
    return _LoadedCatalog(
      version: catalog.catalogVersion,
      stations: List<ChargingStation>.unmodifiable(stations),
    );
  }

  bool _matchesArea(ChargingStation station, ChargingStationSearchArea area) =>
      switch (area) {
        AdministrativeSearchArea(
          :final countryCode,
          :final province,
          :final city,
        ) =>
          _sameText(station.countryCode, countryCode) &&
              (province == null || _sameText(station.province, province)) &&
              (city == null || _sameText(station.city, city)),
        BoundingBoxSearchArea(:final southWest, :final northEast) =>
          _insideBounds(station, southWest, northEast),
        RadiusSearchArea(:final center, :final radiusMeters) => _insideRadius(
          station,
          center,
          radiusMeters,
        ),
      };

  static bool _insideBounds(
    ChargingStation station,
    GeoCoordinate southWest,
    GeoCoordinate northEast,
  ) {
    final coordinate = station.coordinates;
    if (coordinate == null) return false;
    return coordinate.latitude >= southWest.latitude &&
        coordinate.latitude <= northEast.latitude &&
        coordinate.longitude >= southWest.longitude &&
        coordinate.longitude <= northEast.longitude;
  }

  bool _insideRadius(
    ChargingStation station,
    GeoCoordinate center,
    double radiusMeters,
  ) {
    final coordinate = station.coordinates;
    if (coordinate == null) return false;
    return _distanceCalculator.distanceMeters(coordinate, center) <=
        radiusMeters;
  }

  static bool _matchesConnectors(
    ChargingStation station,
    Set<ConnectorType> requested,
  ) {
    if (requested.isEmpty) return true;
    for (final connector in _allConnectors(station)) {
      if (connector.type != null && requested.contains(connector.type)) {
        return true;
      }
    }
    return false;
  }

  static bool _matchesEstablishmentTypes(
    ChargingStation station,
    Set<ChargingEstablishmentType> requested,
  ) =>
      requested.isEmpty ||
      (station.establishmentType != null &&
          requested.contains(station.establishmentType));

  static bool _matchesAccessTypes(
    ChargingStation station,
    Set<ChargingStationAccessType> requested,
  ) => requested.isEmpty || requested.contains(station.accessType);

  static Iterable<StationConnector> _allConnectors(
    ChargingStation station,
  ) sync* {
    yield* station.connectorSummaries ?? const <StationConnector>[];
    for (final point in station.chargingPoints ?? const <ChargingPoint>[]) {
      yield* point.connectors ?? const <StationConnector>[];
    }
  }

  static bool _sameText(String? first, String? second) =>
      first != null &&
      second != null &&
      first.trim().toLowerCase() == second.trim().toLowerCase();

  ChargingStationRepositoryException _translateFailure(
    Object error,
    StackTrace stackTrace,
  ) {
    final diagnostic = switch (error) {
      ChargingStationAssetDataSourceException() =>
        ChargingStationCatalogDiagnostic(
          errorType: ChargingStationDataErrorType.assetReadFailure,
          fieldPath: ChargingStationAssetDataSource.assetPath,
          message: 'Failed to read the charging-station asset.',
          cause: error.cause,
          stackTrace: error.stackTrace,
        ),
      ChargingStationDataFormatException() => ChargingStationCatalogDiagnostic(
        errorType: error.errorType,
        fieldPath: error.fieldPath,
        featureId: error.featureId,
        message: error.message,
        cause: error.cause ?? error,
        stackTrace: error.causeStackTrace ?? stackTrace,
      ),
      FormatException() => ChargingStationCatalogDiagnostic(
        errorType: ChargingStationDataErrorType.invalidStructure,
        fieldPath: r'$',
        message: error.message,
        cause: error,
        stackTrace: stackTrace,
      ),
      ArgumentError() => ChargingStationCatalogDiagnostic(
        errorType: ChargingStationDataErrorType.invalidDomainValue,
        fieldPath: 'catalog',
        message: error.message.toString(),
        cause: error,
        stackTrace: stackTrace,
      ),
      TypeError() => ChargingStationCatalogDiagnostic(
        errorType: ChargingStationDataErrorType.invalidStructure,
        fieldPath: r'$',
        message: error.toString(),
        cause: error,
        stackTrace: stackTrace,
      ),
      _ => ChargingStationCatalogDiagnostic(
        errorType: ChargingStationDataErrorType.unexpected,
        fieldPath: 'catalog',
        message: error.toString(),
        cause: error,
        stackTrace: stackTrace,
      ),
    };
    final failure = switch (error) {
      ChargingStationAssetDataSourceException() =>
        ChargingStationRepositoryFailure.unavailable,
      ChargingStationDataFormatException() ||
      FormatException() ||
      ArgumentError() ||
      TypeError() => ChargingStationRepositoryFailure.invalidResponse,
      _ => ChargingStationRepositoryFailure.unexpected,
    };
    _recordDiagnostic(diagnostic);
    return ChargingStationRepositoryException(failure);
  }

  void _reportLegacyAccessConflict(ChargingStationModel model) {
    final accessType = model.accessType;
    final legacyValue = model.publicAccessConfirmed;
    if (!model.accessTypeWasExplicit ||
        legacyValue == null ||
        accessType == null ||
        (accessType == 'public') == legacyValue) {
      return;
    }
    _recordDiagnostic(
      ChargingStationCatalogDiagnostic(
        errorType: ChargingStationDataErrorType.legacyAccessConflict,
        fieldPath: 'features.properties.accessType',
        featureId: model.id,
        message:
            'Explicit accessType conflicts with publicAccessConfirmed; '
            'accessType is retained as canonical.',
        severity: ChargingStationCatalogDiagnosticSeverity.warning,
      ),
    );
  }

  void _recordDiagnostic(ChargingStationCatalogDiagnostic diagnostic) {
    _diagnostics.add(diagnostic);
    try {
      _diagnosticReporter?.call(diagnostic);
    } catch (_) {
      // A diagnostic sink must never change repository behavior.
    }
  }

  static int _decodeCursor(
    String? cursor, {
    required String catalogVersion,
    required String criteriaKey,
    required int pageSize,
    required int matchCount,
  }) {
    if (cursor == null) return 0;
    try {
      final decoded = jsonDecode(cursor);
      const expectedKeys = {
        'formatVersion',
        'catalogVersion',
        'criteriaKey',
        'offset',
        'checksum',
      };
      if (decoded is Map<String, dynamic> &&
          decoded.length == expectedKeys.length &&
          decoded.keys.toSet().containsAll(expectedKeys) &&
          decoded['formatVersion'] == _cursorFormatVersion &&
          decoded['catalogVersion'] == catalogVersion &&
          decoded['criteriaKey'] == criteriaKey &&
          decoded['offset'] is int &&
          decoded['checksum'] is String) {
        final offset = decoded['offset'] as int;
        final checksum = decoded['checksum'] as String;
        if (offset > 0 &&
            offset < matchCount &&
            offset % pageSize == 0 &&
            checksum == _cursorChecksum(catalogVersion, criteriaKey, offset)) {
          return offset;
        }
      }
    } on FormatException {
      // Converted below to the repository's semantic invalidCriteria failure.
    }
    throw const ChargingStationRepositoryException(
      ChargingStationRepositoryFailure.invalidCriteria,
    );
  }

  static String _encodeCursor(
    String catalogVersion,
    String criteriaKey,
    int offset,
  ) => jsonEncode({
    'formatVersion': _cursorFormatVersion,
    'catalogVersion': catalogVersion,
    'criteriaKey': criteriaKey,
    'offset': offset,
    'checksum': _cursorChecksum(catalogVersion, criteriaKey, offset),
  });

  static String _criteriaKey(ChargingStationSearchCriteria criteria) {
    final area = switch (criteria.area) {
      AdministrativeSearchArea(
        :final countryCode,
        :final province,
        :final city,
      ) =>
        {
          'kind': 'administrative',
          'countryCode': countryCode.trim().toLowerCase(),
          'province': _normalizeText(province),
          'city': _normalizeText(city),
        },
      BoundingBoxSearchArea(:final southWest, :final northEast) => {
        'kind': 'boundingBox',
        'southWest': [
          _doubleKey(southWest.latitude),
          _doubleKey(southWest.longitude),
        ],
        'northEast': [
          _doubleKey(northEast.latitude),
          _doubleKey(northEast.longitude),
        ],
      },
      RadiusSearchArea(:final center, :final radiusMeters) => {
        'kind': 'radius',
        'center': [_doubleKey(center.latitude), _doubleKey(center.longitude)],
        'radiusMeters': _doubleKey(radiusMeters),
      },
    };
    final connectorTypes =
        criteria.connectorTypes.map((connector) => connector.name).toList()
          ..sort();
    final establishmentTypes =
        criteria.establishmentTypes.map((type) => type.name).toList()..sort();
    final accessTypes = criteria.accessTypes.map((type) => type.name).toList()
      ..sort();
    // pageSize determines the page boundaries and is part of continuation
    // identity. Add any future result-affecting filter here as well.
    return jsonEncode({
      'area': area,
      'connectorTypes': connectorTypes,
      'establishmentTypes': establishmentTypes,
      'accessTypes': accessTypes,
      'pageSize': criteria.pageSize,
    });
  }

  static String? _normalizeText(String? value) => value?.trim().toLowerCase();

  static String _doubleKey(double value) => value.toStringAsPrecision(17);

  static String _cursorChecksum(
    String catalogVersion,
    String criteriaKey,
    int offset,
  ) {
    final bytes = utf8.encode(
      jsonEncode([_cursorFormatVersion, catalogVersion, criteriaKey, offset]),
    );
    var crc = 0xffffffff;
    for (final byte in bytes) {
      crc ^= byte;
      for (var bit = 0; bit < 8; bit++) {
        crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
      }
    }
    final checksum = (crc ^ 0xffffffff) & 0xffffffff;
    return checksum.toRadixString(16).padLeft(8, '0');
  }
}

class _LoadedCatalog {
  const _LoadedCatalog({required this.version, required this.stations});

  final String version;
  final List<ChargingStation> stations;
}
