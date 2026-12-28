class DataHealthSnapshot {
  const DataHealthSnapshot({
    required this.generatedAt,
    required this.actressCount,
    required this.workCount,
    required this.storedWorkCount,
    required this.notStoredWorkCount,
    required this.missingReleaseDateCount,
    required this.missingStudioCount,
    required this.missingPublisherCount,
    required this.missingSeriesCount,
    required this.missingCardImageCount,
    required this.missingDetailImageCount,
    required this.metadataWorkCount,
    required this.missingImageWorkCount,
    required this.missingProvenanceCount,
    required this.pendingDeletionCount,
    required this.jobCounts,
    required this.sourceErrorCounts,
    this.warnings = const [],
  });

  final DateTime generatedAt;
  final int actressCount;
  final int workCount;
  final int storedWorkCount;
  final int notStoredWorkCount;
  final int missingReleaseDateCount;
  final int missingStudioCount;
  final int missingPublisherCount;
  final int missingSeriesCount;
  final int missingCardImageCount;
  final int missingDetailImageCount;

  /// Distinct works missing at least one metadata field. This is the
  /// number shown on the health tile and equals the drill-down list
  /// length; the per-field counts above may sum to more.
  final int metadataWorkCount;

  /// Distinct works missing a card and/or detail image reference.
  final int missingImageWorkCount;
  final int missingProvenanceCount;
  final int pendingDeletionCount;
  final Map<String, int> jobCounts;
  final Map<String, int> sourceErrorCounts;
  final List<String> warnings;

  double get storedRatio => workCount == 0 ? 0 : storedWorkCount / workCount;

  int get metadataIssueCount => metadataWorkCount;
}

/// A drill-down list reachable from the data-health page.
enum DataHealthIssueKind {
  actresses,
  works,
  storedWorks,
  notStoredWorks,
  metadata,
  missingImages,
  missingProvenance,
  pendingDeletions,
}

enum DataHealthMissingField {
  releaseDate,
  studio,
  publisher,
  series,
  cardImage,
  detailImage,
  provenance,
}

/// One row of a data-health drill-down list: an actress, a work, or a
/// pending-deletion path, depending on [DataHealthIssueKind].
class DataHealthIssueItem {
  const DataHealthIssueItem({
    this.workId,
    this.actressId,
    this.actressIds = const [],
    this.actressName,
    this.code,
    this.title,
    this.missingFields = const [],
    this.path,
    this.workCount,
  });

  final int? workId;

  /// The actress herself for the actress list, or the first linked
  /// actress for a work (used as the work-detail context).
  final int? actressId;

  /// All actresses linked to the work, in name order.
  final List<int> actressIds;

  /// Linked actress names joined for display, when known.
  final String? actressName;
  final String? code;
  final String? title;
  final List<DataHealthMissingField> missingFields;

  /// Pending-deletion file path.
  final String? path;

  /// Number of works for an actress row.
  final int? workCount;
}
