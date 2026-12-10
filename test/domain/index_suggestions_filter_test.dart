import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

void main() {
  group('filterIndexSuggestions', () {
    final entries = [
      const PokemonIndexEntry(id: 1, name: 'bulbasaur', detailUrl: ''),
      const PokemonIndexEntry(id: 4, name: 'charmander', detailUrl: ''),
      const PokemonIndexEntry(id: 5, name: 'charmeleon', detailUrl: ''),
      const PokemonIndexEntry(id: 6, name: 'charizard', detailUrl: ''),
      const PokemonIndexEntry(id: 7, name: 'squirtle', detailUrl: ''),
      const PokemonIndexEntry(id: 25, name: 'pikachu', detailUrl: ''),
      const PokemonIndexEntry(id: 26, name: 'raichu', detailUrl: ''),
    ];

    List<String> names(
      Iterable<PokemonIndexEntry> list,
      String query, {
      int limit = 5,
      String languageCode = 'en',
    }) => filterIndexSuggestions(
      list,
      query,
      limit: limit,
      languageCode: languageCode,
    ).map((e) => e.name).toList();

    test('returns empty list when query length is below minLength', () {
      expect(filterIndexSuggestions(entries, ''), isEmpty);
      expect(filterIndexSuggestions(entries, 'c'), isEmpty);
      expect(filterIndexSuggestions(entries, '  c  '), isEmpty);
    });

    test('matches Pokémon by name substring case-insensitively', () {
      expect(names(entries, 'CHAR'), ['charmander', 'charmeleon', 'charizard']);
    });

    test('matches Pokémon by numeric ID and formatted ID prefix', () {
      expect(names(entries, '25'), ['pikachu']);
      expect(names(entries, '#004'), ['charmander']);
    });

    test('caps returned suggestions at limit', () {
      final manyEntries = List.generate(
        10,
        (i) => PokemonIndexEntry(id: i + 100, name: 'test-$i', detailUrl: ''),
      );
      final results = filterIndexSuggestions(manyEntries, 'test', limit: 3);
      expect(results.length, 3);
    });

    test('returns empty list when no matches are found', () {
      expect(filterIndexSuggestions(entries, 'unknown'), isEmpty);
    });

    test('supports natural search queries for form terms and grouping', () {
      final catalog = [
        const PokemonIndexEntry(id: 6, name: 'charizard', detailUrl: ''),
        const PokemonIndexEntry(
          id: 10034,
          name: 'charizard-mega-x',
          detailUrl: '',
          parentSpeciesId: 6,
          parentSpeciesName: 'charizard',
          formCategory: PokemonFormCategory.mega,
        ),
        const PokemonIndexEntry(
          id: 10103,
          name: 'vulpix-alola',
          detailUrl: '',
          parentSpeciesId: 37,
          parentSpeciesName: 'vulpix',
          formCategory: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.alola,
        ),
      ];

      expect(names(catalog, 'mega'), ['charizard-mega-x']);
      expect(names(catalog, 'alola'), ['vulpix-alola']);
      expect(names(catalog, 'charizard'), ['charizard', 'charizard-mega-x']);
    });

    test('suggests newer Mega entries from an enriched catalog', () {
      final catalog = PokemonFormClassifier.enrichEntries(const [
        PokemonIndexEntry(id: 398, name: 'staraptor', detailUrl: ''),
        PokemonIndexEntry(id: 10999, name: 'staraptor-mega', detailUrl: ''),
      ]);

      expect(names(catalog, 'staraptor'), ['staraptor', 'staraptor-mega']);
      expect(names(catalog, 'mega'), ['staraptor-mega']);
    });

    test('matches localized Italian form terms', () {
      final catalog = [
        const PokemonIndexEntry(
          id: 10077,
          name: 'kyogre-primal',
          detailUrl: '',
          parentSpeciesId: 382,
          parentSpeciesName: 'kyogre',
          formCategory: PokemonFormCategory.primal,
        ),
        const PokemonIndexEntry(
          id: 10198,
          name: 'gengar-gmax',
          detailUrl: '',
          parentSpeciesId: 94,
          parentSpeciesName: 'gengar',
          formCategory: PokemonFormCategory.gmax,
        ),
        const PokemonIndexEntry(
          id: 10008,
          name: 'rotom-wash',
          detailUrl: '',
          parentSpeciesId: 479,
          parentSpeciesName: 'rotom',
          formCategory: PokemonFormCategory.battleMode,
        ),
      ];

      expect(names(catalog, 'archeo', languageCode: 'it'), ['kyogre-primal']);
      expect(names(catalog, 'gigamax', languageCode: 'it'), ['gengar-gmax']);
      expect(names(catalog, 'lavaggio', languageCode: 'it'), ['rotom-wash']);
      expect(names(catalog, 'lavaggio'), isEmpty);
    });

    test(
      'does not match canonical species on substrings of internal canonical enum name',
      () {
        final catalog = [
          const PokemonIndexEntry(id: 1, name: 'bulbasaur', detailUrl: ''),
          const PokemonIndexEntry(id: 4, name: 'charmander', detailUrl: ''),
          const PokemonIndexEntry(id: 10, name: 'caterpie', detailUrl: ''),
          const PokemonIndexEntry(id: 95, name: 'onix', detailUrl: ''),
        ];

        expect(names(catalog, 'ca'), ['caterpie']);
        expect(names(catalog, 'on'), ['onix']);
        expect(names(catalog, 'an'), ['charmander']);
      },
    );
  });
}
