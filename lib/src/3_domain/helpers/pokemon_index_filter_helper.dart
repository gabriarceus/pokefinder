import 'package:pokefinder/src/3_domain/entities/pokedex_form_filter.dart';
import 'package:pokefinder/src/3_domain/entities/pokedex_sort_order.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_form_category.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_regional_group.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_type.dart';

/// Pure helper for filtering and sorting [PokemonIndexEntry] lists.
class PokemonIndexFilterHelper {
  const PokemonIndexFilterHelper._();

  /// Filters and sorts [entries] according to the given criteria.
  static List<PokemonIndexEntry> filterAndSort({
    required List<PokemonIndexEntry> entries,
    String query = '',
    int? generation,
    Set<PokemonType> selectedTypes = const {},
    Map<PokemonType, Set<int>> typeIdMap = const {},
    PokedexSortOrder sortOrder = PokedexSortOrder.idAscending,
    PokedexFormFilter formFilter = PokedexFormFilter.canonicalOnly,
    bool includeCosmeticForms = false,
    String languageCode = 'en',
  }) {
    final normalizedQuery = query.trim().toLowerCase();

    // Compute type matching ID set if types are selected and typeIdMap has entries
    Set<int>? allowedTypeIds;
    final hasAllSelectedTypesInMap =
        selectedTypes.isNotEmpty && selectedTypes.every(typeIdMap.containsKey);

    if (hasAllSelectedTypesInMap) {
      for (final type in selectedTypes) {
        final idsForType = typeIdMap[type]!;
        if (allowedTypeIds == null) {
          allowedTypeIds = Set<int>.from(idsForType);
        } else {
          allowedTypeIds = allowedTypeIds.intersection(idsForType);
        }
      }
    }

    final filtered = entries.where((entry) {
      // 1. Cosmetic forms suppression
      if (!includeCosmeticForms &&
          entry.formCategory == PokemonFormCategory.cosmetic) {
        return false;
      }

      // 2. Form Category filter
      switch (formFilter) {
        case PokedexFormFilter.canonicalOnly:
          if (normalizedQuery.isEmpty && entry.isAlternateForm) {
            return false;
          }
        case PokedexFormFilter.all:
          break;
        case PokedexFormFilter.mega:
          if (entry.formCategory != PokemonFormCategory.mega &&
              entry.formCategory != PokemonFormCategory.primal) {
            return false;
          }
        case PokedexFormFilter.regional:
          if (entry.formCategory != PokemonFormCategory.regional) {
            return false;
          }
        case PokedexFormFilter.gmax:
          if (entry.formCategory != PokemonFormCategory.gmax) {
            return false;
          }
      }

      // 3. Text Search: natural searches ("mega", "alola", species name, ID)
      if (normalizedQuery.isNotEmpty) {
        final matchesQuery = PokemonIndexFilterHelper.matchesQuery(
          entry,
          normalizedQuery,
          languageCode: languageCode,
        );
        if (!matchesQuery) {
          return false;
        }
      }

      // 4. Dual generation filter (parent species generation or introduction generation)
      if (generation != null && generation > 0) {
        final matchesGen =
            entry.generation == generation ||
            entry.effectiveSpeciesGeneration == generation ||
            entry.effectiveIntroductionGeneration == generation;
        if (!matchesGen) {
          return false;
        }
      }

      // 5. Type filter
      if (selectedTypes.isNotEmpty) {
        if (entry.types.isNotEmpty) {
          if (!selectedTypes.every(entry.types.contains)) {
            return false;
          }
        } else if (hasAllSelectedTypesInMap && allowedTypeIds != null) {
          if (!allowedTypeIds.contains(entry.id)) {
            return false;
          }
        } else {
          return false;
        }
      }

      return true;
    }).toList();

    // 6. Interleaved sorting: alternate forms sorted directly beneath parent species
    switch (sortOrder) {
      case PokedexSortOrder.idAscending:
        filtered.sort(compareBySpecies);
      case PokedexSortOrder.idDescending:
        filtered.sort((a, b) => compareBySpecies(a, b, descending: true));
      case PokedexSortOrder.nameAscending:
        filtered.sort((a, b) => a.name.compareTo(b.name));
      case PokedexSortOrder.nameDescending:
        filtered.sort((a, b) => b.name.compareTo(a.name));
    }

    return filtered;
  }

  /// Whether [entry] matches [normalizedQuery] (trimmed, lowercase) by name,
  /// localized display name, species, id, or a form keyword (`mega`, `archeo`, …).
  static bool matchesQuery(
    PokemonIndexEntry entry,
    String normalizedQuery, {
    String languageCode = 'en',
  }) {
    final englishName = entry.displayName.toLowerCase();
    final matchesName =
        entry.name.toLowerCase().contains(normalizedQuery) ||
        englishName.contains(normalizedQuery) ||
        (languageCode != 'en' &&
            entry
                .getDisplayName(languageCode: languageCode)
                .toLowerCase()
                .contains(normalizedQuery)) ||
        entry.effectiveParentSpeciesName.toLowerCase().contains(
          normalizedQuery,
        );

    // Prefix match on the numeric ids: `25` matches 25 and 250 but never 125
    // or 1025. A leading `#` is accepted and zero padding is ignored, so
    // `#004` and `004` both match 4.
    final rawIdQuery = normalizedQuery.startsWith('#')
        ? normalizedQuery.substring(1)
        : normalizedQuery;
    final idQuery = rawIdQuery.replaceFirst(_leadingZeros, '');
    final matchesId =
        idQuery.isNotEmpty &&
        _digitsOnly.hasMatch(idQuery) &&
        (entry.id.toString().startsWith(idQuery) ||
            entry.effectiveParentSpeciesId.toString().startsWith(idQuery));

    // Only entries without a name or id match pay for the keyword switch.
    return matchesName ||
        matchesId ||
        switch (normalizedQuery) {
          'mega' => entry.formCategory == PokemonFormCategory.mega,
          'primal' ||
          'archeo' => entry.formCategory == PokemonFormCategory.primal,
          'gmax' || 'gigamax' => entry.formCategory == PokemonFormCategory.gmax,
          'regional' ||
          'regionali' => entry.formCategory == PokemonFormCategory.regional,
          'alola' => entry.regionalGroup == PokemonRegionalGroup.alola,
          'galar' => entry.regionalGroup == PokemonRegionalGroup.galar,
          'hisui' => entry.regionalGroup == PokemonRegionalGroup.hisui,
          'paldea' => entry.regionalGroup == PokemonRegionalGroup.paldea,
          _ => false,
        };
  }

  static final RegExp _digitsOnly = RegExp(r'^\d+$');
  static final RegExp _leadingZeros = RegExp(r'^0+');

  /// Orders entries by parent species id, each species before its forms,
  /// then by id. [descending] reverses the species and id order only.
  static int compareBySpecies(
    PokemonIndexEntry a,
    PokemonIndexEntry b, {
    bool descending = false,
  }) {
    final sign = descending ? -1 : 1;
    final parentComp = a.effectiveParentSpeciesId.compareTo(
      b.effectiveParentSpeciesId,
    );
    if (parentComp != 0) return sign * parentComp;
    if (!a.isAlternateForm && b.isAlternateForm) return -1;
    if (a.isAlternateForm && !b.isAlternateForm) return 1;
    return sign * a.id.compareTo(b.id);
  }
}
