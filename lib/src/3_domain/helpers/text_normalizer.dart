/// Utility for cleaning and normalizing text received from external sources.
class TextNormalizer {
  const TextNormalizer._();

  static final RegExp _whitespace = RegExp(r'\s+');

  /// Normalizes formatting artifacts (form feeds, carriage returns, broken linefeeds)
  /// and collapses consecutive whitespace characters into a single space.
  static String cleanPokeApiText(String text) {
    if (text.isEmpty) return '';

    return text.replaceAll(_whitespace, ' ').trim();
  }
}
