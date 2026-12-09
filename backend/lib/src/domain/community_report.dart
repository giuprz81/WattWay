/// A user-submitted observation, kept distinct from operator-sourced status.
enum CommunityReportType { working, outOfService, maintenance, accessIssue }

enum CommunityReportModerationStatus { pending, approved, rejected }

/// How much weight the age of a report should carry when it is displayed.
enum CommunityReportFreshness { recent, reducedValidity, historical }

enum CommunityReportSummaryStatus {
  noRecentReports,
  reportsWithoutConsensus,
  consensus,
  conflictingReports,
}

class CommunityReport {
  CommunityReport({
    required String id,
    required String stationId,
    String? connectorId,
    required this.type,
    String? observation,
    required DateTime createdAt,
    this.moderationStatus = CommunityReportModerationStatus.pending,
    required String authorId,
  }) : id = _requiredText(id, 'id'),
       stationId = _requiredText(stationId, 'stationId'),
       connectorId = _optionalIdentifier(connectorId, 'connectorId'),
       observation = _normalizeObservation(observation),
       createdAt = createdAt.toUtc(),
       authorId = _requiredText(authorId, 'authorId');

  final String id;
  final String stationId;
  final String? connectorId;
  final CommunityReportType type;
  final String? observation;
  final DateTime createdAt;
  final CommunityReportModerationStatus moderationStatus;

  /// Opaque internal identity used for deduplication and consensus only.
  /// It must never be included in a public representation.
  final String authorId;
}

/// Public-safe representation. It intentionally omits author identity and
/// moderation state; only reports approved for public display are projected.
class CommunityReportView {
  const CommunityReportView({
    required this.id,
    required this.stationId,
    required this.connectorId,
    required this.type,
    required this.observation,
    required this.createdAt,
    required this.freshness,
  });

  final String id;
  final String stationId;
  final String? connectorId;
  final CommunityReportType type;
  final String? observation;
  final DateTime createdAt;
  final CommunityReportFreshness freshness;
}

/// A summary of community reports, never an operator-confirmed or live status.
class CommunityReportSummary {
  const CommunityReportSummary({
    required this.status,
    required this.reportedType,
    required this.distinctAuthorCount,
    required this.latestReportAt,
    required this.freshness,
  });

  final CommunityReportSummaryStatus status;

  /// Set only when a single report type reaches the distinct-author threshold.
  final CommunityReportType? reportedType;

  /// Number of distinct authors represented in this summary, never identities.
  final int distinctAuthorCount;
  final DateTime? latestReportAt;

  /// Null when there are no reports in the current 24-hour window.
  final CommunityReportFreshness? freshness;

  bool get hasConsensus =>
      status == CommunityReportSummaryStatus.consensus && reportedType != null;
}

class StationCommunityReports {
  StationCommunityReports({
    required List<CommunityReportView> reports,
    required this.summary,
  }) : reports = List.unmodifiable(reports);

  final List<CommunityReportView> reports;
  final CommunityReportSummary summary;
}

String _requiredText(String value, String field) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    throw ArgumentError.value(value, field, 'must not be empty');
  }
  return normalized;
}

String? _optionalIdentifier(String? value, String field) {
  if (value == null) return null;
  return _requiredText(value, field);
}

String? _normalizeObservation(String? value) {
  if (value == null) return null;
  final normalized = value.trim();
  if (normalized.isEmpty) return null;

  // Count Unicode code points without adding a dependency. Some combined
  // emoji can comprise multiple code points and therefore count as multiple.
  if (normalized.runes.length > maxCommunityReportObservationCodePoints) {
    throw ArgumentError.value(
      value,
      'observation',
      'must not exceed $maxCommunityReportObservationCodePoints characters',
    );
  }
  return normalized;
}

const maxCommunityReportObservationCodePoints = 280;
