import 'package:pokefinder/src/3_domain/entities/pokemon_form_category.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_index_filter_helper.dart';

/// Filters [entries] returning up to [limit] matching entries for [query] when
/// trimmed length is at least [minLength].
List<PokemonIndexEntry> filterIndexSuggestions(
  Iterable<PokemonIndexEntry> entries,
  String query, {
  int minLength = 2,
  int limit = 5,
  String languageCode = 'en',
}) {
  final normalized = query.trim().toLowerCase();
  if (normalized.length < minLength) return const [];

  final matches =
      entries
          .where(
            (entry) =>
                entry.formCategory != PokemonFormCategory.cosmetic &&
                PokemonIndexFilterHelper.matchesQuery(
                  entry,
                  normalized,
                  languageCode: languageCode,
                ),
          )
          .toList()
        ..sort(PokemonIndexFilterHelper.compareBySpecies);

  return matches.take(limit).toList();
}
