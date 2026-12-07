import 'package:pokefinder/src/3_domain/entities/pokemon_form_category.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_regional_group.dart';
import 'package:pokefinder/src/3_domain/helpers/canonical_species_data.dart';
import 'package:pokefinder/src/3_domain/helpers/mega_evolution_data.dart';
import 'package:pokefinder/src/3_domain/helpers/string_casing_extensions.dart';

/// First PokeAPI id of an alternate form: lower ids are species.
const int kFirstFormId = 10001;

/// Pure domain utility for classifying Pokémon alternate forms, resolving parent
/// species in O(1) time, formatting localized display titles, and tracking generation bounds.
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

  /// Resolves the canonical parent species numeric Pokédex ID for [name] and [id] in O(1) time.
  static int resolveParentSpeciesId(
    String name, {
    int? id,
    Map<String, int>? canonicalLookup,
  }) {
    if (id != null && id > 0 && id < kFirstFormId) {
      return id;
    }

    final lookup = canonicalLookup ?? kCanonicalSpeciesNameToId;
    if (lookup.containsKey(name)) {
      return lookup[name]!;
    }

    final parts = name.split('-');
    for (var i = parts.length - 1; i >= 1; i--) {
      final candidate = parts.sublist(0, i).join('-');
      if (lookup.containsKey(candidate)) {
        return lookup[candidate]!;
      }
    }

    return id ?? 0;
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

  /// Longest canonical species slug that prefixes [name].
  ///
  /// The id-based parent name can be the default form slug
  /// (`darmanitan-standard`), while form names carry the plain species prefix
  /// (`darmanitan-galar-zen`). Returns an empty string when nothing matches.
  static String resolveSpeciesSlugPrefix(
    String name, {
    Map<String, int>? canonicalLookup,
  }) {
    final lookup = canonicalLookup ?? kCanonicalSpeciesNameToId;
    final parts = name.toLowerCase().split('-');
    for (var i = parts.length; i >= 1; i--) {
      final candidate = parts.sublist(0, i).join('-');
      if (lookup.containsKey(candidate)) return candidate;
    }
    return '';
  }

  /// Classifies the [PokemonFormCategory] of a Pokémon from its wire name and ID.
  ///
  /// Purely structural: a `-mega` name yields [PokemonFormCategory.mega] even
  /// for a species with no Mega Evolution. Use [hasMegaEvolution] to decide
  /// whether a species advertises one.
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
        return _isLaterGenerationMega(name) ? 9 : 6;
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

  /// Formats official Pokémon display name with localized English and Italian support.
  static String formatDisplayName({
    required String name,
    required String parentSpeciesName,
    required PokemonFormCategory category,
    PokemonRegionalGroup? regionalGroup,
    String languageCode = 'en',
  }) {
    final cleanParent = _cleanCanonicalDisplayName(parentSpeciesName);
    final isIt = languageCode.toLowerCase().startsWith('it');

    switch (category) {
      case PokemonFormCategory.canonical:
        return _cleanCanonicalDisplayName(name);

      case PokemonFormCategory.mega:
        if (name.endsWith('-mega-x')) return 'Mega $cleanParent X';
        if (name.endsWith('-mega-y')) return 'Mega $cleanParent Y';
        if (name.endsWith('-mega-z')) return 'Mega $cleanParent Z';
        return 'Mega $cleanParent';

      case PokemonFormCategory.primal:
        return isIt ? 'Archeo $cleanParent' : 'Primal $cleanParent';

      case PokemonFormCategory.regional:
        final group = regionalGroup ?? resolveRegionalGroup(name);
        final base = switch (group) {
          PokemonRegionalGroup.alola =>
            isIt ? '$cleanParent di Alola' : 'Alolan $cleanParent',
          PokemonRegionalGroup.galar =>
            isIt ? '$cleanParent di Galar' : 'Galarian $cleanParent',
          PokemonRegionalGroup.hisui =>
            isIt ? '$cleanParent di Hisui' : 'Hisuian $cleanParent',
          PokemonRegionalGroup.paldea =>
            isIt ? '$cleanParent di Paldea' : 'Paldean $cleanParent',
          null => '$cleanParent (${category.name.toDisplayCase()})',
        };
        final qualifier = _regionalQualifier(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
          group: group,
        );
        return qualifier == null ? base : '$base ($qualifier)';

      case PokemonFormCategory.gmax:
        final base = isIt ? '$cleanParent Gigamax' : 'Gigantamax $cleanParent';
        final qualifier = _gmaxQualifier(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
        );
        return qualifier == null ? base : '$base ($qualifier)';

      case PokemonFormCategory.battleMode:
        return _formatBattleModeName(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
          cleanParent: cleanParent,
          isItalian: isIt,
        );

      case PokemonFormCategory.cosmetic:
        return _formatSuffixName(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
          cleanParent: cleanParent,
        );
    }
  }

  /// Whether [name] is spelled as a Mega form (`-mega`, `-mega-x`, `-mega-y`,
  /// `-mega-z`), regardless of whether the species actually has one.
  static bool isMegaFormName(String name) {
    final lower = name.toLowerCase();
    return lower.endsWith('-mega') ||
        lower.endsWith('-mega-x') ||
        lower.endsWith('-mega-y') ||
        lower.endsWith('-mega-z');
  }

  /// Whether the species [name] belongs to has a real Mega Evolution.
  ///
  /// The index ships `-mega` resources for species that never had one, so the
  /// name alone cannot answer this.
  static bool hasMegaEvolution(String name) {
    if (!isMegaFormName(name)) return false;
    var candidate = name.toLowerCase().split('-mega').first;
    while (true) {
      if (kMegaEvolutionSpecies.contains(candidate)) return true;
      final cut = candidate.lastIndexOf('-');
      if (cut < 0) return false;
      candidate = candidate.substring(0, cut);
    }
  }

  /// Whether [formName] is a form that actually exists in the games.
  ///
  /// Excludes the vestigial `-mega` resources the index ships for species with
  /// no Mega Evolution.
  static bool hasRealForm(String formName) =>
      !isMegaFormName(formName) || hasMegaEvolution(formName);

  /// Enriches a list of [PokemonIndexEntry] with parent resolution, classification,
  /// and tracks available alternate forms on canonical species entries.
  static List<PokemonIndexEntry> enrichEntries(
    List<PokemonIndexEntry> entries, {
    Map<String, int>? canonicalLookup,
    Map<int, String>? idToNameLookup,
  }) {
    final nameLookup = canonicalLookup ?? kCanonicalSpeciesNameToId;
    final idLookup = idToNameLookup ?? kCanonicalSpeciesIdToName;

    // Track which parent species have alternate forms and their categories
    final formsByParentId = <int, Set<PokemonFormCategory>>{};

    final preClassified = entries.where((entry) => hasRealForm(entry.name)).map(
      (entry) {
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
      },
    ).toList();

    return preClassified.map((entry) {
      final availableForms =
          formsByParentId[entry.id] ?? const <PokemonFormCategory>{};
      final hasForms = availableForms.isNotEmpty;

      return entry.copyWith(
        hasAlternateForms: hasForms,
        availableFormCategories: availableForms.toList(),
      );
    }).toList();
  }

  /// Whether [name] is a costume or event variant with no gameplay change.
  static bool _isCosmetic(String name) {
    if (name.contains('-cap') ||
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
        name.contains('zarude-dada')) {
      return true;
    }
    return false;
  }

  static String _cleanCanonicalDisplayName(String name) {
    const defaultSuffixes = [
      '-normal',
      '-altered',
      '-land',
      '-standard',
      '-incarnate',
      '-ordinary',
      '-aria',
      '-male',
      '-shield',
      '-average',
      '-50',
      '-baile',
      '-midday',
      '-solo',
      '-red-meteor',
      '-disguised',
      '-amped',
      '-ice',
      '-full-belly',
      '-single-strike',
      '-plant',
      '-red-striped',
      '-two-segment',
      '-zero',
      '-family-of-four',
      '-curly',
      '-green-plumage',
    ];

    var clean = name;
    for (final suffix in defaultSuffixes) {
      if (clean.endsWith(suffix)) {
        clean = clean.substring(0, clean.length - suffix.length);
        break;
      }
    }

    if (clean == 'mr-mime') return 'Mr. Mime';
    if (clean == 'mr-rime') return 'Mr. Rime';
    if (clean == 'mime-jr') return 'Mime Jr.';
    if (clean == 'ho-oh') return 'Ho-Oh';
    if (clean == 'porygon-z') return 'Porygon-Z';
    if (clean == 'type-null') return 'Type: Null';
    if (clean == 'jangmo-o') return 'Jangmo-o';
    if (clean == 'hakamo-o') return 'Hakamo-o';
    if (clean == 'kommo-o') return 'Kommo-o';
    if (clean == 'tapu-koko') return 'Tapu Koko';
    if (clean == 'tapu-lele') return 'Tapu Lele';
    if (clean == 'tapu-bulu') return 'Tapu Bulu';
    if (clean == 'tapu-fini') return 'Tapu Fini';
    if (clean == 'ting-lu') return 'Ting-Lu';
    if (clean == 'chien-pao') return 'Chien-Pao';
    if (clean == 'wo-chien') return 'Wo-Chien';
    if (clean == 'chi-yu') return 'Chi-Yu';

    return clean.toDisplayCase();
  }

  static String _formatBattleModeName({
    required String name,
    required String rawParent,
    required String cleanParent,
    required bool isItalian,
  }) {
    if (name.startsWith('rotom-')) {
      final suffix = name.substring('rotom-'.length);
      return switch (suffix) {
        'wash' => isItalian ? 'Rotom (Lavaggio)' : 'Rotom (Wash)',
        'heat' => isItalian ? 'Rotom (Calore)' : 'Rotom (Heat)',
        'frost' => isItalian ? 'Rotom (Gelo)' : 'Rotom (Frost)',
        'fan' => isItalian ? 'Rotom (Vortice)' : 'Rotom (Fan)',
        'mow' => isItalian ? 'Rotom (Taglio)' : 'Rotom (Mow)',
        _ => 'Rotom (${suffix.toDisplayCase()})',
      };
    }

    if (name.startsWith('deoxys-')) {
      final suffix = name.substring('deoxys-'.length);
      return switch (suffix) {
        'attack' => isItalian ? 'Deoxys (Attacco)' : 'Deoxys (Attack)',
        'defense' => isItalian ? 'Deoxys (Difesa)' : 'Deoxys (Defense)',
        'speed' => isItalian ? 'Deoxys (Velocità)' : 'Deoxys (Speed)',
        _ => 'Deoxys (${suffix.toDisplayCase()})',
      };
    }

    if (name == 'giratina-origin') {
      return isItalian ? 'Giratina (Originale)' : 'Giratina (Origin)';
    }

    if (name == 'shaymin-sky') {
      return isItalian ? 'Shaymin (Cielo)' : 'Shaymin (Sky)';
    }

    if (name == 'aegislash-blade') {
      return isItalian ? 'Aegislash (Spada)' : 'Aegislash (Blade)';
    }

    return _formatSuffixName(
      name: name,
      rawParent: rawParent,
      cleanParent: cleanParent,
    );
  }

  /// Formats [name] as "[cleanParent] (Suffix)", the suffix being what
  /// follows the raw parent slug.
  static String _formatSuffixName({
    required String name,
    required String rawParent,
    required String cleanParent,
  }) {
    final formPart = _formPartAfterParent(name, rawParent) ?? name;
    return '$cleanParent (${formPart.replaceAll('-', ' ').toDisplayCase()})';
  }

  /// Species slug that prefixes [name], falling back to the reported parent.
  static String _rawParentSlug(String name, String parentSpeciesName) {
    final speciesPrefix = resolveSpeciesSlugPrefix(name);
    return speciesPrefix.isNotEmpty
        ? speciesPrefix
        : parentSpeciesName.toLowerCase();
  }

  /// Returns the part of [name] after the raw parent slug, or null when the
  /// name does not start with that slug.
  static String? _formPartAfterParent(String name, String rawParent) {
    if (rawParent.isEmpty) return null;
    final lowerName = name.toLowerCase();
    if (!lowerName.startsWith('$rawParent-')) return null;
    return name.substring(rawParent.length + 1);
  }

  /// Qualifier that follows the regional marker (e.g. `Combat Breed` for
  /// `tauros-paldea-combat-breed`), or null for single-variant forms.
  static String? _regionalQualifier({
    required String name,
    required String rawParent,
    required PokemonRegionalGroup? group,
  }) {
    if (group == null) return null;
    final formPart = _formPartAfterParent(name, rawParent);
    if (formPart == null) return null;
    final marker = group.name;
    if (!formPart.startsWith('$marker-')) return null;
    final qualifier = formPart.substring(marker.length + 1);
    return qualifier.isEmpty ? null : qualifier.toDisplayCase();
  }

  /// Sub-form qualifier of a Gigantamax form (e.g. `Rapid Strike` for
  /// `urshifu-rapid-strike-gmax`), or null when the form has none.
  static String? _gmaxQualifier({
    required String name,
    required String rawParent,
  }) {
    final formPart = _formPartAfterParent(name, rawParent);
    if (formPart == null || formPart == 'gmax') return null;
    final qualifier = formPart.endsWith('-gmax')
        ? formPart.substring(0, formPart.length - '-gmax'.length)
        : formPart;
    return qualifier.isEmpty ? null : qualifier.toDisplayCase();
  }

  /// Whether [name] is a Mega Evolution introduced after Generation 6 (the
  /// Legends: Z-A and Mega Dimension forms).
  static bool _isLaterGenerationMega(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('-mega-z')) return true;
    var candidate = lower.split('-mega').first;
    while (true) {
      if (kLaterGenerationMegaSpecies.contains(candidate)) return true;
      final cut = candidate.lastIndexOf('-');
      if (cut < 0) return false;
      candidate = candidate.substring(0, cut);
    }
  }
}
