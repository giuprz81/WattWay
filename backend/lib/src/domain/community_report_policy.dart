import 'community_report.dart';

/// Applies freshness, public-visibility and consensus rules to report data.
class CommunityReportPolicy {
  const CommunityReportPolicy();

  /// Conservative MVP threshold: three independent authors make a single
  /// observation or repeated submissions by one account insufficient to form
  /// a community consensus. This remains a community signal, not operator
  /// confirmation or live availability.
  static const consensusAuthorThreshold = 3;
  static const recentWindow = Duration(hours: 2);
  static const currentWindow = Duration(hours: 24);

  StationCommunityReports evaluate({
    required String stationId,
    String? connectorId,
    required Iterable<CommunityReport> reports,
    required DateTime now,
  }) {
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

    final utcNow = now.toUtc();
    final matching = reports.where((report) {
      if (report.stationId != normalizedStationId) return false;
      if (normalizedConnectorId == null) return true;
      return report.connectorId == null ||
          report.connectorId == normalizedConnectorId;
    });

    // Pending reports remain private until moderation approves them. Rejected
    // reports never appear in a public result. Future-dated records are
    // excluded defensively; submissions receive their timestamp from server.
    final approved = matching
        .where(
          (report) =>
              report.moderationStatus ==
                  CommunityReportModerationStatus.approved &&
              !report.createdAt.isAfter(utcNow),
        )
        .toList();

    approved.sort((left, right) {
      final byTime = right.createdAt.compareTo(left.createdAt);
      return byTime != 0 ? byTime : left.id.compareTo(right.id);
    });

    final publicViews = approved
        .map(
          (report) => CommunityReportView(
            id: report.id,
            stationId: report.stationId,
            connectorId: report.connectorId,
            type: report.type,
            observation: report.observation,
            createdAt: report.createdAt,
            freshness: freshnessOf(report, utcNow),
          ),
        )
        .toList(growable: false);

    final current = approved
        .where((report) => utcNow.difference(report.createdAt) <= currentWindow)
        .toList(growable: false);
    return StationCommunityReports(
      reports: publicViews,
      summary: _summarize(current, utcNow),
    );
  }

  CommunityReportFreshness freshnessOf(CommunityReport report, DateTime now) {
    final age = now.toUtc().difference(report.createdAt);
    if (age.isNegative) {
      // Future records should not normally reach the public policy. Classify
      // them conservatively if this method is called directly.
      return CommunityReportFreshness.historical;
    }
    if (age <= recentWindow) return CommunityReportFreshness.recent;
    if (age <= currentWindow) return CommunityReportFreshness.reducedValidity;
    return CommunityReportFreshness.historical;
  }

  CommunityReportSummary _summarize(
    List<CommunityReport> currentReports,
    DateTime now,
  ) {
    if (currentReports.isEmpty) {
      return const CommunityReportSummary(
        status: CommunityReportSummaryStatus.noRecentReports,
        reportedType: null,
        distinctAuthorCount: 0,
        latestReportAt: null,
        freshness: null,
      );
    }

    final authorsByType = <CommunityReportType, Set<String>>{
      for (final type in CommunityReportType.values) type: <String>{},
    };
    for (final report in currentReports) {
      authorsByType[report.type]!.add(report.authorId);
    }

    final qualifyingTypes = CommunityReportType.values
        .where(
          (type) => authorsByType[type]!.length >= consensusAuthorThreshold,
        )
        .toList(growable: false);

    final allAuthors = <String>{
      for (final authors in authorsByType.values) ...authors,
    };
    final latestReportAt = currentReports
        .map((report) => report.createdAt)
        .reduce((left, right) => left.isAfter(right) ? left : right);

    if (qualifyingTypes.length > 1) {
      return CommunityReportSummary(
        status: CommunityReportSummaryStatus.conflictingReports,
        reportedType: null,
        distinctAuthorCount: allAuthors.length,
        latestReportAt: latestReportAt,
        freshness: _summaryFreshness(currentReports, now),
      );
    }

    if (qualifyingTypes.length == 1) {
      final consensusType = qualifyingTypes.single;
      final supportingReports = currentReports
          .where((report) => report.type == consensusType)
          .toList(growable: false);
      final latestSupportingReportAt = supportingReports
          .map((report) => report.createdAt)
          .reduce((left, right) => left.isAfter(right) ? left : right);
      return CommunityReportSummary(
        status: CommunityReportSummaryStatus.consensus,
        reportedType: consensusType,
        distinctAuthorCount: authorsByType[consensusType]!.length,
        latestReportAt: latestSupportingReportAt,
        freshness: _summaryFreshness(supportingReports, now),
      );
    }

    return CommunityReportSummary(
      status: CommunityReportSummaryStatus.reportsWithoutConsensus,
      reportedType: null,
      distinctAuthorCount: allAuthors.length,
      latestReportAt: latestReportAt,
      freshness: _summaryFreshness(currentReports, now),
    );
  }

  CommunityReportFreshness _summaryFreshness(
    List<CommunityReport> reports,
    DateTime now,
  ) {
    // Mark the aggregate with reduced validity if any supporting report is in
    // the 2–24 hour band; no arbitrary numeric weighting is introduced.
    if (reports.any(
      (report) =>
          freshnessOf(report, now) == CommunityReportFreshness.reducedValidity,
    )) {
      return CommunityReportFreshness.reducedValidity;
    }
    return CommunityReportFreshness.recent;
  }
}
