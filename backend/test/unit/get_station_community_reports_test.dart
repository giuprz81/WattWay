import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

final _now = DateTime.utc(2026, 12, 3, 12);

void main() {
  test(
    'queries a station, applies policy and returns public-safe views',
    () async {
      final repository = _FakeCommunityReportRepository([
        _report(id: 'station-wide', authorId: 'a1', connectorId: null),
        _report(id: 'specific', authorId: 'a2', connectorId: 'ccs2'),
        _report(id: 'different', authorId: 'a3', connectorId: 'type2'),
        _report(id: 'other-station', authorId: 'a4', stationId: 'station-2'),
        _report(
          id: 'pending',
          authorId: 'a5',
          moderationStatus: CommunityReportModerationStatus.pending,
        ),
      ]);
      final useCase = GetStationCommunityReports(repository, clock: () => _now);

      final result = await useCase(
        stationId: ' station-1 ',
        connectorId: 'ccs2',
      );

      expect(repository.lastStationId, 'station-1');
      expect(repository.lastConnectorId, 'ccs2');
      expect(result.reports.map((report) => report.id), [
        'specific',
        'station-wide',
      ]);
      expect(
        result.summary.status,
        CommunityReportSummaryStatus.reportsWithoutConsensus,
      );
      expect(result.summary.distinctAuthorCount, 2);
      // The public projection has no authorId or moderationStatus member.
      expect(result.reports.first.type, CommunityReportType.working);
    },
  );

  test('returns no recent reports for an empty repository result', () async {
    final useCase = GetStationCommunityReports(
      _FakeCommunityReportRepository(const []),
      clock: () => _now,
    );

    final result = await useCase(stationId: 'station-1');

    expect(result.reports, isEmpty);
    expect(result.summary.status, CommunityReportSummaryStatus.noRecentReports);
  });

  test('rejects empty station and connector query identifiers', () async {
    final useCase = GetStationCommunityReports(
      _FakeCommunityReportRepository(const []),
      clock: () => _now,
    );

    await expectLater(useCase(stationId: ' '), throwsArgumentError);
    await expectLater(
      useCase(stationId: 'station-1', connectorId: ' '),
      throwsArgumentError,
    );
  });
}

class _FakeCommunityReportRepository implements CommunityReportRepository {
  _FakeCommunityReportRepository(this.reports);

  final List<CommunityReport> reports;
  String? lastStationId;
  String? lastConnectorId;

  @override
  Future<List<CommunityReport>> findByStation({
    required String stationId,
    String? connectorId,
  }) async {
    lastStationId = stationId;
    lastConnectorId = connectorId;
    return reports;
  }

  @override
  Future<void> publish(CommunityReport report) async {}
}

CommunityReport _report({
  required String id,
  required String authorId,
  String stationId = 'station-1',
  String? connectorId,
  CommunityReportModerationStatus moderationStatus =
      CommunityReportModerationStatus.approved,
}) => CommunityReport(
  id: id,
  stationId: stationId,
  connectorId: connectorId,
  type: CommunityReportType.working,
  createdAt: _now.subtract(const Duration(minutes: 10)),
  moderationStatus: moderationStatus,
  authorId: authorId,
);
