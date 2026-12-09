import 'charging_establishment_type.dart';
import 'charging_station_access_type.dart';
import 'connector_type.dart';
import 'geo_coordinate.dart';

/// One mutually exclusive geographic search mode.
sealed class ChargingStationSearchArea {
  const ChargingStationSearchArea();
}

final class AdministrativeSearchArea extends ChargingStationSearchArea {
  AdministrativeSearchArea({
    required String countryCode,
    this.province,
    this.city,
  }) : countryCode = _countryCode(countryCode) {
    _validateOptionalText(province, 'province');
    _validateOptionalText(city, 'city');
  }

  final String countryCode;
  final String? province;
  final String? city;
}

final class BoundingBoxSearchArea extends ChargingStationSearchArea {
  BoundingBoxSearchArea({required this.southWest, required this.northEast}) {
    if (southWest.latitude > northEast.latitude ||
        southWest.longitude > northEast.longitude) {
      throw ArgumentError('Bounding-box southWest must not exceed northEast.');
    }
  }

  final GeoCoordinate southWest;
  final GeoCoordinate northEast;
}

final class RadiusSearchArea extends ChargingStationSearchArea {
  RadiusSearchArea({required this.center, required this.radiusMeters}) {
    if (!radiusMeters.isFinite || radiusMeters <= 0) {
      throw ArgumentError.value(
        radiusMeters,
        'radiusMeters',
        'Must be finite and positive.',
      );
    }
  }

  final GeoCoordinate center;
  final double radiusMeters;
}

/// Search filters use exactly one area, so conflicting geographic filters
/// cannot be represented by this type.
class ChargingStationSearchCriteria {
  ChargingStationSearchCriteria({
    required this.area,
    Set<ConnectorType> connectorTypes = const {},
    Set<ChargingEstablishmentType> establishmentTypes = const {},
    Set<ChargingStationAccessType> accessTypes = const {},
    this.pageSize = 50,
    this.cursor,
  }) : connectorTypes = Set<ConnectorType>.unmodifiable(connectorTypes),
       establishmentTypes = Set<ChargingEstablishmentType>.unmodifiable(
         establishmentTypes,
       ),
       accessTypes = Set<ChargingStationAccessType>.unmodifiable(accessTypes) {
    if (pageSize < 1 || pageSize > 100) {
      throw ArgumentError.value(
        pageSize,
        'pageSize',
        'Must be between 1 and 100.',
      );
    }
    if (cursor != null && cursor!.trim().isEmpty) {
      throw ArgumentError.value(
        cursor,
        'cursor',
        'Must not be blank when provided.',
      );
    }
  }

  final ChargingStationSearchArea area;
  final Set<ConnectorType> connectorTypes;

  /// Empty means no establishment-type restriction.
  final Set<ChargingEstablishmentType> establishmentTypes;

  /// Empty means no access-type restriction; unknown can be requested directly.
  final Set<ChargingStationAccessType> accessTypes;
  final int pageSize;
  final String? cursor;
}

String _countryCode(String value) {
  final normalized = value.trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(normalized)) {
    throw ArgumentError.value(
      value,
      'countryCode',
      'Must be a two-letter code.',
    );
  }
  return normalized;
}

void _validateOptionalText(String? value, String name) {
  if (value != null && value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank when provided.');
  }
}
