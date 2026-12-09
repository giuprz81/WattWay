import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

final _now = DateTime.utc(2026, 12, 3, 12);
const _policy = CommunityReportPolicy();

void main() {
  group('CommunityReportPolicy freshness', () {
    test('classifies exactly two hours as recent', () {
      final result = _evaluate([
        _report(createdAt: _now.subtract(const Duration(hours: 2))),
      ]);

      expect(result.reports.single.freshness, CommunityReportFreshness.recent);
    });

    test('classifies more than two hours and exactly 24 hours as reduced', () {
      final result = _evaluate([
        _report(
          createdAt: _now.subtract(const Duration(hours: 2, microseconds: 1)),
        ),
        _report(
          id: 'report-2',
          authorId: 'author-2',
          createdAt: _now.subtract(const Duration(hours: 24)),
        ),
      ]);

      expect(
        result.reports.map((report) => report.freshness),
        everyElement(CommunityReportFreshness.reducedValidity),
      );
    });

    test('classifies more than 24 hours as historical and excludes it from summary', () {
      final result = _evaluate([
        _report(
          createdAt: _now.subtract(const Duration(hours: 24, microseconds: 1)),
        ),
      ]);

      expect(
        result.reports.single.freshness,
        CommunityReportFreshness.historical,
      );
      expect(
        result.summary.status,
        CommunityReportSummaryStatus.noRecentReports,
      );
      expect(result.summary.reportedType, isNull);
      expect(result.summary.distinctAuthorCount, 0);
    });
  });

  group('CommunityReportPolicy moderation and consensus', () {
    test('does not publish pending or rejected reports', () {
      final result = _evaluate([
        _report(moderationStatus: CommunityReportModerationStatus.pending),
        _report(
          id: 'rejected',
          authorId: 'author-2',
          moderationStatus: CommunityReportModerationStatus.rejected,
        ),
      ]);

      expect(result.reports, isEmpty);
      expect(
        result.summary.status,
        CommunityReportSummaryStatus.noRecentReports,
      );
    });

    test('a single approved report is visible but has no consensus', () {
      final result = _evaluate([
        _report(moderationStatus: CommunityReportModerationStatus.approved),
      ]);

      expect(result.reports, hasLength(1));
      expect(
        result.summary.status,
        CommunityReportSummaryStatus.reportsWithoutConsensus,
      );
      expect(result.summary.reportedType, isNull);
      expect(result.summary.distinctAuthorCount, 1);
      expect(result.summary.hasConsensus, isFalse);
    });

    test('three distinct authors can establish a community consensus', () {
      final result = _evaluate([
        _approved(id: 'r1', authorId: 'a1'),
        _approved(id: 'r2', authorId: 'a2'),
        _approved(id: 'r3', authorId: 'a3'),
      ]);

      expect(result.summary.status, CommunityReportSummaryStatus.consensus);
      expect(result.summary.reportedType, CommunityReportType.working);
      expect(result.summary.distinctAuthorCount, 3);
      expect(result.summary.hasConsensus, isTrue);
    });

    test('multiple reports by one author cannot create consensus', () {
      final result = _evaluate([
        _approved(id: 'r1', authorId: 'same-author'),
        _approved(id: 'r2', authorId: 'same-author'),
        _approved(id: 'r3', authorId: 'same-author'),
        _approved(id: 'r4', authorId: 'same-author'),
      ]);

      expect(
        result.summary.status,
        CommunityReportSummaryStatus.reportsWithoutConsensus,
      );
      expect(result.summary.distinctAuthorCount, 1);
      expect(result.summary.reportedType, isNull);
    });

    test(
      'conflicting types with three authors each do not choose a winner',
      () {
        final result = _evaluate([
          _approved(id: 'w1', authorId: 'a1'),
          _approved(id: 'w2', authorId: 'a2'),
          _approved(id: 'w3', authorId: 'a3'),
          _approved(
            id: 'o1',
            authorId: 'b1',
            type: CommunityReportType.outOfService,
          ),
          _approved(
            id: 'o2',
            authorId: 'b2',
            type: CommunityReportType.outOfService,
          ),
          _approved(
            id: 'o3',
            authorId: 'b3',
            type: CommunityReportType.outOfService,
          ),
        ]);

        expect(
          result.summary.status,
          CommunityReportSummaryStatus.conflictingReports,
        );
        expect(result.summary.reportedType, isNull);
        expect(result.summary.distinctAuthorCount, 6);
      },
    );

    test(
      'uses reduced freshness if any supporting report is older than two hours',
      () {
        final result = _evaluate([
          _approved(id: 'r1', authorId: 'a1'),
          _approved(
            id: 'r2',
            authorId: 'a2',
            createdAt: _now.subtract(const Duration(hours: 3)),
          ),
          _approved(id: 'r3', authorId: 'a3'),
        ]);

        expect(result.summary.status, CommunityReportSummaryStatus.consensus);
        expect(
          result.summary.freshness,
          CommunityReportFreshness.reducedValidity,
        );
      },
    );
  });

  test(
    'filters by station and includes station-wide reports for connector view',
    () {
      final result = _evaluate([
        _approved(id: 'station', authorId: 'a1', connectorId: null),
        _approved(id: 'connector', authorId: 'a2', connectorId: 'ccs2-1'),
        _approved(
          id: 'other-connector',
          authorId: 'a3',
          connectorId: 'type2-1',
        ),
        _approved(id: 'other-station', authorId: 'a4', stationId: 'station-2'),
      ], connectorId: 'ccs2-1');

      expect(result.reports.map((report) => report.id), [
        'connector',
        'station',
      ]);
    },
  );

  test(
    'sorts public report views newest first and omits private author identity',
    () {
      final result = _evaluate([
        _approved(
          id: 'old',
          authorId: 'private-author',
          createdAt: _now.subtract(const Duration(minutes: 30)),
        ),
        _approved(id: 'new', authorId: 'another-private-author'),
      ]);

      expect(result.reports.map((report) => report.id), ['new', 'old']);
      expect(result.reports.first.createdAt.isUtc, isTrue);
      // CommunityReportView exposes no author or moderation field.
      expect(result.reports.first.type, CommunityReportType.working);
    },
  );
}

StationCommunityReports _evaluate(
  List<CommunityReport> reports, {
  String stationId = 'station-1',
  String? connectorId,
}) => _policy.evaluate(
  stationId: stationId,
  connectorId: connectorId,
  reports: reports,
  now: _now,
);

CommunityReport _report({
  String id = 'report-1',
  String stationId = 'station-1',
  String? connectorId,
  CommunityReportType type = CommunityReportType.working,
  String authorId = 'author-1',
  DateTime? createdAt,
  CommunityReportModerationStatus moderationStatus =
      CommunityReportModerationStatus.approved,
}) => CommunityReport(
  id: id,
  stationId: stationId,
  connectorId: connectorId,
  type: type,
  observation: null,
  createdAt: createdAt ?? _now.subtract(const Duration(minutes: 10)),
  moderationStatus: moderationStatus,
  authorId: authorId,
);

CommunityReport _approved({
  required String id,
  required String authorId,
  CommunityReportType type = CommunityReportType.working,
  String stationId = 'station-1',
  String? connectorId,
  DateTime? createdAt,
}) => _report(
  id: id,
  authorId: authorId,
  type: type,
  stationId: stationId,
  connectorId: connectorId,
  createdAt: createdAt,
  moderationStatus: CommunityReportModerationStatus.approved,
);
