/// Verification of source data, not a claim about live charger availability.
enum StationVerificationStatus { unverified, verified, disputed, stale }

/// Provenance captured when a station record is imported or reviewed.
class StationSourceRecord {
  StationSourceRecord({
    required String sourceName,
    required this.importedAt,
    this.externalId,
    this.url,
    this.licenseReference,
    this.sourceUpdatedAt,
    this.lastVerifiedAt,
    this.verificationStatus = StationVerificationStatus.unverified,
  }) : sourceName = _nonBlank(sourceName, 'sourceName') {
    if (externalId != null && externalId!.trim().isEmpty) {
      throw ArgumentError.value(externalId, 'externalId', 'Must not be blank.');
    }
    if (url != null && url!.trim().isEmpty) {
      throw ArgumentError.value(url, 'url', 'Must not be blank.');
    }
    if (licenseReference != null && licenseReference!.trim().isEmpty) {
      throw ArgumentError.value(
        licenseReference,
        'licenseReference',
        'Must not be blank.',
      );
    }
    if (verificationStatus == StationVerificationStatus.verified &&
        lastVerifiedAt == null) {
      throw ArgumentError('Verified source records require lastVerifiedAt.');
    }
  }

  final String sourceName;
  final String? externalId;
  final String? url;
  final String? licenseReference;
  final DateTime? sourceUpdatedAt;
  final DateTime importedAt;
  final DateTime? lastVerifiedAt;
  final StationVerificationStatus verificationStatus;
}

String _nonBlank(String value, String name) {
  if (value.trim().isEmpty) {
    throw ArgumentError.value(value, name, 'Must not be blank.');
  }
  return value;
}
