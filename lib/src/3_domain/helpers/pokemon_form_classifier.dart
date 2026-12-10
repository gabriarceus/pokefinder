import 'package:pokefinder/src/3_domain/entities/pokemon_form_category.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_regional_group.dart';
import 'package:pokefinder/src/3_domain/helpers/canonical_species_data.dart';
import 'package:pokefinder/src/3_domain/helpers/mega_evolution_data.dart';

/// First PokeAPI id of an alternate form: lower ids are species.
const int kFirstFormId = 10001;

/// Pure domain utility for classifying Pokémon alternate forms, resolving parent
/// species in O(1) time, and tracking generation bounds.
class PokemonFormClassifier {
  const PokemonFormClassifier._();

  /// Default generation bounds helper for canonical Pokémon IDs.
  static int resolveGeneration(int id) {
    if (id >= 1 && id <= 151) return 1;
    if (id >= 152 && id <= 251) return 2;
    if (id >= 252 && id <= 386) return 3;
    if (id >= 387 && id <= 493) return 4;
    if (id >= 494 && id <= 649) return 5;
    if (id >= 650 && id <= 721) return 6;
    if (id >= 722 && id <= 809) return 7;
    if (id >= 810 && id <= 905) return 8;
    if (id >= 906 && id <= 1025) return 9;
    return 0;
  }

  /// Resolves the canonical parent species numeric Pokédex ID for [name] and
  /// [id] in O(1) time.
  static int resolveParentSpeciesId(
    String name, {
    int? id,
    Map<String, int>? canonicalLookup,
  }) {
    if (id != null && id > 0 && id < kFirstFormId) {
      return id;
    }

    final lookup = canonicalLookup ?? kCanonicalSpeciesNameToId;
    return _matchCanonicalPrefix(name, lookup)?.id ?? id ?? 0;
  }

  /// Resolves the canonical parent species name slug for [parentId].
  static String resolveParentSpeciesName(
    int parentId, {
    Map<int, String>? idToNameLookup,
    String fallback = '',
  }) {
    final lookup = idToNameLookup ?? kCanonicalSpeciesIdToName;
    return lookup[parentId] ?? fallback;
  }

  /// Canonical species slug that prefixes [name].
  ///
  /// Collapses default-form aliases (`urshifu-single-strike` -> `urshifu`) to
  /// the shortest prefix mapping to the same species id so form qualifiers
  /// remain intact, while keeping distinct species (`porygon-z` vs `porygon`)
  /// separate. Returns an empty string when nothing matches.
  static String resolveSpeciesSlugPrefix(
    String name, {
    Map<String, int>? canonicalLookup,
  }) {
    final lookup = canonicalLookup ?? kCanonicalSpeciesNameToId;
    return _matchCanonicalPrefix(name, lookup)?.prefix ?? '';
  }

  static ({String prefix, int id})? _matchCanonicalPrefix(
    String name,
    Map<String, int> lookup,
  ) {
    final parts = name.toLowerCase().split('-');
    for (var i = parts.length; i >= 1; i--) {
      final candidate = parts.sublist(0, i).join('-');
      final speciesId = lookup[candidate];
      if (speciesId != null) {
        var shortest = candidate;
        for (var j = i - 1; j >= 1; j--) {
          final shorter = parts.sublist(0, j).join('-');
          if (lookup[shorter] == speciesId) {
            shortest = shorter;
          }
        }
        return (prefix: shortest, id: speciesId);
      }
    }
    return null;
  }

  /// Classifies the [PokemonFormCategory] of a Pokémon from its wire name and ID.
  static PokemonFormCategory classifyCategory(String name, {int? id}) {
    if ((id != null && id > 0 && id < kFirstFormId) ||
        (id == null && kCanonicalSpeciesNameToId.containsKey(name))) {
      return PokemonFormCategory.canonical;
    }

    if (isMegaFormName(name)) {
      return PokemonFormCategory.mega;
    }

    if (name.endsWith('-primal')) {
      return PokemonFormCategory.primal;
    }

    // Before the regional check: costumes such as `pikachu-alola-cap` carry a
    // region name but are not regional forms.
    if (_isCosmetic(name)) {
      return PokemonFormCategory.cosmetic;
    }

    if (name.contains('-alola') ||
        name.contains('-galar') ||
        name.contains('-hisui') ||
        name.contains('-paldea')) {
      return PokemonFormCategory.regional;
    }

    if (name.endsWith('-gmax')) {
      return PokemonFormCategory.gmax;
    }

    return PokemonFormCategory.battleMode;
  }

  /// Resolves the [PokemonRegionalGroup] if this form is regional, otherwise null.
  static PokemonRegionalGroup? resolveRegionalGroup(String name) {
    if (_isCosmetic(name)) return null;
    if (name.contains('-alola')) return PokemonRegionalGroup.alola;
    if (name.contains('-galar')) return PokemonRegionalGroup.galar;
    if (name.contains('-hisui')) return PokemonRegionalGroup.hisui;
    if (name.contains('-paldea')) return PokemonRegionalGroup.paldea;
    return null;
  }

  /// Resolves the franchise introduction generation when the form or species debuted.
  static int resolveIntroductionGeneration({
    required String name,
    required PokemonFormCategory category,
    PokemonRegionalGroup? regionalGroup,
    required int parentSpeciesId,
  }) {
    switch (category) {
      case PokemonFormCategory.canonical:
        return resolveGeneration(parentSpeciesId);
      case PokemonFormCategory.mega:
        return _isGen6Mega(name) ? 6 : 9;
      case PokemonFormCategory.primal:
        return 6;
      case PokemonFormCategory.regional:
        return switch (regionalGroup) {
          PokemonRegionalGroup.alola => 7,
          PokemonRegionalGroup.galar => 8,
          PokemonRegionalGroup.hisui => 8,
          PokemonRegionalGroup.paldea => 9,
          null => 7,
        };
      case PokemonFormCategory.gmax:
        return 8;
      case PokemonFormCategory.cosmetic:
        if (name.contains('-totem')) return 7;
        return resolveGeneration(parentSpeciesId);
      case PokemonFormCategory.battleMode:
        // Only Zygarde's 10%, Complete and Power Construct forms debuted with
        // Sun and Moon; the base 50% form belongs to the parent generation.
        if (name.startsWith('zygarde-10') ||
            name.startsWith('zygarde-complete') ||
            name.contains('power-construct')) {
          return 7;
        }
        // Cross-generation battle forms whose parent species is older.
        if (name.startsWith('dialga-origin') ||
            name.startsWith('palkia-origin')) {
          return 8;
        }
        if (name.startsWith('greninja-ash')) return 7;
        if (name.startsWith('ursaluna-bloodmoon')) return 9;
        return resolveGeneration(parentSpeciesId);
    }
  }

  /// Whether [name] is spelled as a Mega form (`-mega`, `-mega-x`, `-mega-y`,
  /// `-mega-z`).
  static bool isMegaFormName(String name) {
    final lower = name.toLowerCase();
    return lower.endsWith('-mega') ||
        lower.endsWith('-mega-x') ||
        lower.endsWith('-mega-y') ||
        lower.endsWith('-mega-z');
  }

  /// Enriches a list of [PokemonIndexEntry] with parent resolution, classification,
  /// and tracks available alternate forms on canonical species entries.
  static List<PokemonIndexEntry> enrichEntries(
    List<PokemonIndexEntry> entries, {
    Map<String, int>? canonicalLookup,
    Map<int, String>? idToNameLookup,
  }) {
    final nameLookup = canonicalLookup ?? kCanonicalSpeciesNameToId;
    final idLookup = idToNameLookup ?? kCanonicalSpeciesIdToName;

    final formsByParentId = <int, Set<PokemonFormCategory>>{};

    final preClassified = entries.map((entry) {
      final category = classifyCategory(entry.name, id: entry.id);
      final regionalGroup = resolveRegionalGroup(entry.name);
      final parentId = resolveParentSpeciesId(
        entry.name,
        id: entry.id,
        canonicalLookup: nameLookup,
      );
      final parentName = resolveParentSpeciesName(
        parentId,
        idToNameLookup: idLookup,
        fallback: entry.name,
      );
      final introGen = resolveIntroductionGeneration(
        name: entry.name,
        category: category,
        regionalGroup: regionalGroup,
        parentSpeciesId: parentId,
      );
      final speciesGen = resolveGeneration(parentId);

      // An unresolved form can resolve its own id as parent. Counting it
      // would make the entry advertise itself as an alternate form.
      if (category != PokemonFormCategory.canonical && parentId != entry.id) {
        formsByParentId.putIfAbsent(parentId, () => {}).add(category);
      }

      return entry.copyWith(
        parentSpeciesId: parentId,
        parentSpeciesName: parentName,
        formCategory: category,
        regionalGroup: regionalGroup,
        introductionGeneration: introGen,
        speciesGeneration: speciesGen,
      );
    }).toList();

    return preClassified.map((entry) {
      final availableForms =
          formsByParentId[entry.id] ?? const <PokemonFormCategory>{};
      return entry.copyWith(
        hasAlternateForms: availableForms.isNotEmpty,
        availableFormCategories: availableForms.toList(),
      );
    }).toList();
  }

  /// Whether [name] is a costume or event variant with no gameplay change.
  static bool _isCosmetic(String name) {
    return name.contains('-cap') ||
        name.contains('-costume') ||
        name.contains('-totem') ||
        name.contains('-cosplay') ||
        name.contains('-starter') ||
        name.startsWith('pikachu-rock-star') ||
        name.startsWith('pikachu-belle') ||
        name.startsWith('pikachu-pop-star') ||
        name.startsWith('pikachu-phd') ||
        name.startsWith('pikachu-libre') ||
        name.contains('magearna-original') ||
        name.contains('zarude-dada');
  }

  /// Whether [name] is a Mega Evolution from the original Generation 6 set.
  static bool _isGen6Mega(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('-mega-z')) return false;
    return kGen6MegaSpecies.contains(lower.split('-mega').first);
  }
}
