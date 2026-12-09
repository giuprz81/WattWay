import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  group('CommunityReport', () {
    for (final type in CommunityReportType.values) {
      test('accepts report type $type', () {
        final report = _report(type: type);

        expect(report.type, type);
        expect(
          report.moderationStatus,
          CommunityReportModerationStatus.pending,
        );
      });
    }

    test('normalizes identifiers, optional text and creation time to UTC', () {
      final localCreatedAt = DateTime(2026, 12, 3, 10);
      final report = _report(
        id: ' report-1 ',
        stationId: ' station-1 ',
        connectorId: ' connector-1 ',
        observation: '  Funciona bien.  ',
        createdAt: localCreatedAt,
      );

      expect(report.id, 'report-1');
      expect(report.stationId, 'station-1');
      expect(report.connectorId, 'connector-1');
      expect(report.observation, 'Funciona bien.');
      expect(report.createdAt.isUtc, isTrue);
      expect(report.createdAt, localCreatedAt.toUtc());
    });

    test('treats a blank observation as absent', () {
      expect(_report(observation: '  ').observation, isNull);
    });

    test('rejects blank required identifiers', () {
      expect(() => _report(id: ' '), throwsArgumentError);
      expect(() => _report(stationId: '\t'), throwsArgumentError);
      expect(() => _report(authorId: ''), throwsArgumentError);
    });

    test('rejects a provided blank connector identifier', () {
      expect(() => _report(connectorId: '  '), throwsArgumentError);
    });

    test('accepts exactly 280 observation code points', () {
      final report = _report(observation: 'a' * 280);

      expect(report.observation!.runes.length, 280);
    });

    test('rejects observations longer than 280 code points', () {
      expect(() => _report(observation: 'a' * 281), throwsArgumentError);
    });
  });
}

CommunityReport _report({
  String id = 'report-1',
  String stationId = 'station-1',
  String? connectorId,
  CommunityReportType type = CommunityReportType.working,
  String? observation,
  DateTime? createdAt,
  CommunityReportModerationStatus moderationStatus =
      CommunityReportModerationStatus.pending,
  String authorId = 'author-1',
}) => CommunityReport(
  id: id,
  stationId: stationId,
  connectorId: connectorId,
  type: type,
  observation: observation,
  createdAt: createdAt ?? DateTime.utc(2026, 12, 3, 12),
  moderationStatus: moderationStatus,
  authorId: authorId,
);
