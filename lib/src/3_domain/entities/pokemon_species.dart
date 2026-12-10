import 'package:equatable/equatable.dart';

/// Flavor text entry tied to a language and game version.
class PokemonSpeciesFlavorText extends Equatable {
  const PokemonSpeciesFlavorText({
    required this.text,
    required this.language,
    required this.version,
  });

  final String text;
  final String language;
  final String version;

  @override
  List<Object?> get props => [text, language, version];
}

/// Domain entity representing detailed species metadata for a Pokémon.
class PokemonSpecies extends Equatable {
  const PokemonSpecies({
    required this.id,
    required this.name,
    required this.flavorTexts,
    required this.genera,
    this.generation,
    this.habitat,
    this.captureRate,
    this.baseHappiness,
    this.evolutionChainUrl,
  });

  final int id;
  final String name;
  final List<PokemonSpeciesFlavorText> flavorTexts;
  final Map<String, String> genera;
  final String? generation;
  final String? habitat;
  final int? captureRate;
  final int? baseHappiness;
  final String? evolutionChainUrl;

  /// Resolves the most appropriate genus description for [languageCode],
  /// falling back to English when unavailable.
  String genusFor(String? languageCode) {
    if (languageCode != null) {
      final localized = genera[languageCode];
      if (localized != null && localized.isNotEmpty) return localized;
    }
    final english = genera['en'];
    if (english != null && english.isNotEmpty) return english;
    return '';
  }

  /// Resolves the most appropriate Pokédex flavor text for [languageCode] and [version],
  /// prioritizing active language and matching version with fallback to English.
  String flavorTextFor({String? languageCode, String? version}) {
    if (flavorTexts.isEmpty) return '';

    final lang = languageCode ?? 'en';

    if (version != null && version.isNotEmpty && version != 'all') {
      // 1. Target language + target version
      final exactMatch = _lastNonEmptyText(language: lang, version: version);
      if (exactMatch.isNotEmpty) return exactMatch;

      // 2. English + target version
      if (lang != 'en') {
        final enVersionMatch = _lastNonEmptyText(
          language: 'en',
          version: version,
        );
        if (enVersionMatch.isNotEmpty) return enVersionMatch;
      }
    }

    // 3. Target language + any version (prefer most recent entry)
    final langMatch = _lastNonEmptyText(language: lang);
    if (langMatch.isNotEmpty) return langMatch;

    // 4. English + any version (prefer most recent entry)
    return _lastNonEmptyText(language: 'en');
  }

  /// Latest entry with non-empty [text] matching the given filters.
  ///
  /// Empty PokeAPI entries never shadow a later usable one.
  String _lastNonEmptyText({String? language, String? version}) {
    for (var i = flavorTexts.length - 1; i >= 0; i--) {
      final entry = flavorTexts[i];
      if (entry.text.isEmpty) continue;
      if (language != null && entry.language != language) continue;
      if (version != null && entry.version != version) continue;
      return entry.text;
    }
    return '';
  }

  @override
  List<Object?> get props => [
    id,
    name,
    flavorTexts,
    genera,
    generation,
    habitat,
    captureRate,
    baseHappiness,
    evolutionChainUrl,
  ];
}
