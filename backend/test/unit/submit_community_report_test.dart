import 'package:test/test.dart';
import 'package:wattway_routes_backend/wattway_routes_backend.dart';

void main() {
  test(
    'publishes a pending report using trusted author context and UTC clock',
    () async {
      final repository = _FakeCommunityReportRepository();
      final localTime = DateTime(2026, 12, 3, 10);
      final useCase = SubmitCommunityReport(
        repository,
        clock: () => localTime,
        idGenerator: () => 'generated-id',
      );

      await useCase(
        const SubmitCommunityReportCommand(
          stationId: 'station-1',
          connectorId: 'connector-1',
          type: CommunityReportType.maintenance,
          observation: 'Mantenimiento en curso',
        ),
        context: const CommunityReportSubmissionContext(
          authenticatedAuthorId: 'opaque-user-7',
        ),
      );

      final saved = repository.published!;
      expect(saved.id, 'generated-id');
      expect(saved.stationId, 'station-1');
      expect(saved.connectorId, 'connector-1');
      expect(saved.type, CommunityReportType.maintenance);
      expect(saved.observation, 'Mantenimiento en curso');
      expect(saved.authorId, 'opaque-user-7');
      expect(saved.createdAt, localTime.toUtc());
      expect(saved.createdAt.isUtc, isTrue);
      expect(saved.moderationStatus, CommunityReportModerationStatus.pending);
      expect(repository.publishCalls, 1);
    },
  );

  test('propagates repository failures', () async {
    final repository = _FakeCommunityReportRepository(
      publishError: StateError('storage failure'),
    );
    final useCase = SubmitCommunityReport(
      repository,
      clock: () => DateTime.utc(2026),
      idGenerator: () => 'id',
    );

    await expectLater(
      useCase(
        const SubmitCommunityReportCommand(
          stationId: 'station-1',
          type: CommunityReportType.working,
        ),
        context: const CommunityReportSubmissionContext(
          authenticatedAuthorId: 'author-1',
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });
}

class _FakeCommunityReportRepository implements CommunityReportRepository {
  _FakeCommunityReportRepository({this.publishError});

  final Object? publishError;
  CommunityReport? published;
  int publishCalls = 0;

  @override
  Future<List<CommunityReport>> findByStation({
    required String stationId,
    String? connectorId,
  }) async => const [];

  @override
  Future<void> publish(CommunityReport report) async {
    publishCalls++;
    if (publishError != null) throw publishError!;
    published = report;
  }
}
