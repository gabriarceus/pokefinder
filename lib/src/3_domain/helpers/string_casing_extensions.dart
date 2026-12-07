/// String casing helpers for turning raw identifiers into display text.
extension StringCasingExtensions on String {
  /// Returns this string with its first character upper-cased and the rest
  /// left untouched. Empty strings are returned unchanged.
  String capitalize() {
    if (isEmpty) return this;
    return '${this[0].toUpperCase()}${substring(1)}';
  }

  /// Replaces hyphens with spaces and title-cases every resulting word,
  /// lowering the remaining characters. Turns API slugs (e.g. "ultra-sun")
  /// into display text (e.g. "Ultra Sun") and never leaves ALL-CAPS words
  /// (e.g. "MYSTERY-ITEM" becomes "Mystery Item").
  String toDisplayCase() {
    return replaceAll('-', ' ')
        .split(' ')
        .map(
          (word) => word.isNotEmpty
              ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}'
              : '',
        )
        .join(' ');
  }
}
