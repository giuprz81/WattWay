import 'dart:math';

import '../domain/community_report.dart';
import '../domain/community_report_repository.dart';

class SubmitCommunityReportCommand {
  const SubmitCommunityReportCommand({
    required this.stationId,
    this.connectorId,
    required this.type,
    this.observation,
  });

  final String stationId;
  final String? connectorId;
  final CommunityReportType type;
  final String? observation;
}

/// This context is expected to be created by trusted application code after
/// authentication. It must never be populated from a public request body.
class CommunityReportSubmissionContext {
  const CommunityReportSubmissionContext({required this.authenticatedAuthorId});

  final String authenticatedAuthorId;
}

typedef CommunityReportClock = DateTime Function();
typedef CommunityReportIdGenerator = String Function();

class SubmitCommunityReport {
  SubmitCommunityReport(
    this._repository, {
    CommunityReportClock? clock,
    CommunityReportIdGenerator? idGenerator,
  }) : _clock = clock ?? _utcNow,
       _idGenerator = idGenerator ?? _generateOpaqueId;

  final CommunityReportRepository _repository;
  final CommunityReportClock _clock;
  final CommunityReportIdGenerator _idGenerator;

  Future<void> call(
    SubmitCommunityReportCommand command, {
    required CommunityReportSubmissionContext context,
  }) async {
    final report = CommunityReport(
      id: _idGenerator(),
      stationId: command.stationId,
      connectorId: command.connectorId,
      type: command.type,
      observation: command.observation,
      createdAt: _clock().toUtc(),
      moderationStatus: CommunityReportModerationStatus.pending,
      authorId: context.authenticatedAuthorId,
    );
    await _repository.publish(report);
  }
}

DateTime _utcNow() => DateTime.now().toUtc();

String _generateOpaqueId() {
  final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return 'community_$hex';
}

final Random _secureRandom = Random.secure();
