/// Canonical form of a work code for search matching.
///
/// Ignores the separators commonly used in work codes, but keeps every
/// other character so a CJK query remains a real query instead of turning
/// into an empty string. `abc123`, `ABC 123`, and `ABC-123` all
/// canonicalize to `ABC123`.
String canonicalizeWorkCode(String value) {
  return value.toUpperCase().replaceAll(RegExp(r'[\s\-_./]+'), '');
}
