import 'emergency_charging_candidate.dart';

/// Deterministically ordered nearby stations split by emergency eligibility.
class EmergencyChargingSearchResult {
  EmergencyChargingSearchResult({
    required List<EmergencyChargingCandidate> recommendations,
    required List<EmergencyChargingCandidate> nonRecommendedCandidates,
  }) : recommendations = List<EmergencyChargingCandidate>.unmodifiable(
         recommendations,
       ),
       nonRecommendedCandidates = List<EmergencyChargingCandidate>.unmodifiable(
         nonRecommendedCandidates,
       ) {
    final identifiers = <String>{};
    for (final candidate in this.recommendations) {
      if (!candidate.isReliableRecommendation ||
          !identifiers.add(candidate.station.id)) {
        throw ArgumentError(
          'Recommendations must be eligible and station IDs must be unique.',
        );
      }
    }
    for (final candidate in this.nonRecommendedCandidates) {
      if (candidate.isReliableRecommendation ||
          !identifiers.add(candidate.station.id)) {
        throw ArgumentError(
          'Non-recommended candidates must have issues and station IDs '
          'must be unique.',
        );
      }
    }
  }

  final List<EmergencyChargingCandidate> recommendations;
  final List<EmergencyChargingCandidate> nonRecommendedCandidates;
}
