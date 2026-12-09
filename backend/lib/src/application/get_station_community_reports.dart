import '../domain/community_report.dart';
import '../domain/community_report_policy.dart';
import '../domain/community_report_repository.dart';

typedef _Clock = DateTime Function();

class GetStationCommunityReports {
  GetStationCommunityReports(
    this._repository, {
    CommunityReportPolicy policy = const CommunityReportPolicy(),
    _Clock? clock,
  }) : _policy = policy,
       _clock = clock ?? _utcNow;

  final CommunityReportRepository _repository;
  final CommunityReportPolicy _policy;
  final _Clock _clock;

  Future<StationCommunityReports> call({
    required String stationId,
    String? connectorId,
  }) async {
    final normalizedStationId = stationId.trim();
    if (normalizedStationId.isEmpty) {
      throw ArgumentError.value(stationId, 'stationId', 'must not be empty');
    }
    final normalizedConnectorId = connectorId?.trim();
    if (connectorId != null && normalizedConnectorId!.isEmpty) {
      throw ArgumentError.value(
        connectorId,
        'connectorId',
        'must not be empty when provided',
      );
    }

    final reports = await _repository.findByStation(
      stationId: normalizedStationId,
      connectorId: normalizedConnectorId,
    );
    return _policy.evaluate(
      stationId: normalizedStationId,
      connectorId: normalizedConnectorId,
      reports: reports,
      now: _clock().toUtc(),
    );
  }
}

DateTime _utcNow() => DateTime.now().toUtc();
