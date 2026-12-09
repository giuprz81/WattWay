import 'community_report.dart';

abstract interface class CommunityReportRepository {
  /// Stores a report. Implementations must not treat its station ID as
  /// catalog-verified: the backend does not currently contain a station
  /// catalog or a station-ID validation source.
  Future<void> publish(CommunityReport report);

  /// Returns retained reports for [stationId]. With no [connectorId], returns
  /// station-wide and connector-specific reports. With a [connectorId], also
  /// includes station-wide reports plus reports for that exact connector.
  /// Domain decides which reports are public and which count as current.
  Future<List<CommunityReport>> findByStation({
    required String stationId,
    String? connectorId,
  });
}
