/// Why two actress cards look like the same person.
enum DuplicateActressReason {
  sameName,
  nameMatchesAlias,
  sameAlias,
  sharedWorks,
}

/// One actress card as shown in duplicate detection / merge picking.
class ActressCardSummary {
  const ActressCardSummary({
    required this.id,
    required this.name,
    required this.imgPath,
    required this.workCount,
    required this.aliases,
    required this.trackingEnabled,
  });

  final int id;
  final String name;
  final String imgPath;
  final int workCount;
  final List<String> aliases;
  final bool trackingEnabled;
}

/// A pair of cards that may be the same person. Detection never merges
/// on its own; the user confirms every merge.
class DuplicateActressCandidate {
  const DuplicateActressCandidate({
    required this.first,
    required this.second,
    required this.reasons,
    required this.sharedWorkCount,
  });

  final ActressCardSummary first;
  final ActressCardSummary second;
  final Set<DuplicateActressReason> reasons;
  final int sharedWorkCount;
}

class ActressMergeReport {
  const ActressMergeReport({
    required this.primaryId,
    required this.primaryName,
    required this.secondaryId,
    required this.secondaryName,
    required this.worksCarriedOver,
    required this.totalWorks,
  });

  final int primaryId;
  final String primaryName;
  final int secondaryId;
  final String secondaryName;

  /// Works that were only on the removed card and now link to the survivor.
  final int worksCarriedOver;
  final int totalWorks;
}

/// Thrown when a merge cannot run because a scrape job is still active
/// for one of the cards. The UI maps this to a plain-language message.
class ActressMergeActiveJobException implements Exception {
  const ActressMergeActiveJobException();

  @override
  String toString() => 'ActressMergeActiveJobException';
}
