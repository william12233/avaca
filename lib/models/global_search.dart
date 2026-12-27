/// One actress row in the home global-search results.
class ActressSearchHit {
  const ActressSearchHit({
    required this.id,
    required this.name,
    this.imagePath,
    this.matchedAlias,
    this.matchedTag,
  });

  final int id;
  final String name;
  final String? imagePath;

  /// The alias that matched the query, when the match came from an alias.
  final String? matchedAlias;

  /// The tag that matched the query, when neither name nor alias matched.
  final String? matchedTag;
}

/// One work row in the home global-search results.
class WorkSearchHit {
  const WorkSearchHit({
    required this.id,
    required this.code,
    required this.title,
    this.releaseDate,
    this.coverImagePath,
    this.actressNames = const [],
    this.isStored = false,
  });

  final int id;
  final String code;
  final String title;
  final String? releaseDate;
  final String? coverImagePath;

  /// Linked actress names, or credited performer names when unlinked.
  final List<String> actressNames;
  final bool isStored;
}

/// Grouped global-search results with full match counts.
///
/// [actresses] and [works] are capped per section; [actressCount] and
/// [workCount] always report the total number of matches.
class GlobalSearchResults {
  const GlobalSearchResults({
    required this.actresses,
    required this.actressCount,
    required this.works,
    required this.workCount,
  });

  static const empty = GlobalSearchResults(
    actresses: [],
    actressCount: 0,
    works: [],
    workCount: 0,
  );

  final List<ActressSearchHit> actresses;
  final int actressCount;
  final List<WorkSearchHit> works;
  final int workCount;

  bool get isEmpty => actressCount == 0 && workCount == 0;
}
