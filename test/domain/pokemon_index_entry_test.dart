import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

void main() {
  group('PokemonIndexEntry', () {
    test('creates entry with correct properties and derived URLs', () {
      const entry = PokemonIndexEntry(
        id: 25,
        name: 'pikachu',
        detailUrl: 'https://pokeapi.co/api/v2/pokemon/25/',
        types: [PokemonType.electric],
      );

      expect(entry.id, 25);
      expect(entry.name, 'pikachu');
      expect(entry.detailUrl, 'https://pokeapi.co/api/v2/pokemon/25/');
      expect(entry.types, [PokemonType.electric]);
      expect(entry.dexNumberDisplay, '#0025');
      expect(
        entry.officialArtworkUrl,
        'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/other/official-artwork/25.png',
      );
      expect(entry.displaySpriteUrl, entry.officialArtworkUrl);
    });

    test('respects customSpriteUrl when provided', () {
      const entry = PokemonIndexEntry(
        id: 1,
        name: 'bulbasaur',
        detailUrl: 'https://pokeapi.co/api/v2/pokemon/1/',
        customSpriteUrl: 'https://custom.sprite/1.png',
      );

      expect(entry.displaySpriteUrl, 'https://custom.sprite/1.png');
    });

    test('correctly maps generation from Pokédex numeric ID ranges', () {
      expect(
        const PokemonIndexEntry(
          id: 1,
          name: 'bulbasaur',
          detailUrl: '',
        ).generation,
        1,
      );
      expect(
        const PokemonIndexEntry(id: 151, name: 'mew', detailUrl: '').generation,
        1,
      );
      expect(
        const PokemonIndexEntry(
          id: 152,
          name: 'chikorita',
          detailUrl: '',
        ).generation,
        2,
      );
      expect(
        const PokemonIndexEntry(
          id: 251,
          name: 'celebi',
          detailUrl: '',
        ).generation,
        2,
      );
      expect(
        const PokemonIndexEntry(
          id: 252,
          name: 'treecko',
          detailUrl: '',
        ).generation,
        3,
      );
      expect(
        const PokemonIndexEntry(
          id: 386,
          name: 'deoxys',
          detailUrl: '',
        ).generation,
        3,
      );
      expect(
        const PokemonIndexEntry(
          id: 387,
          name: 'turtwig',
          detailUrl: '',
        ).generation,
        4,
      );
      expect(
        const PokemonIndexEntry(
          id: 493,
          name: 'arceus',
          detailUrl: '',
        ).generation,
        4,
      );
      expect(
        const PokemonIndexEntry(
          id: 494,
          name: 'victini',
          detailUrl: '',
        ).generation,
        5,
      );
      expect(
        const PokemonIndexEntry(
          id: 649,
          name: 'genesect',
          detailUrl: '',
        ).generation,
        5,
      );
      expect(
        const PokemonIndexEntry(
          id: 650,
          name: 'chespin',
          detailUrl: '',
        ).generation,
        6,
      );
      expect(
        const PokemonIndexEntry(
          id: 721,
          name: 'volcanion',
          detailUrl: '',
        ).generation,
        6,
      );
      expect(
        const PokemonIndexEntry(
          id: 722,
          name: 'rowlet',
          detailUrl: '',
        ).generation,
        7,
      );
      expect(
        const PokemonIndexEntry(
          id: 809,
          name: 'melmetal',
          detailUrl: '',
        ).generation,
        7,
      );
      expect(
        const PokemonIndexEntry(
          id: 810,
          name: 'grookey',
          detailUrl: '',
        ).generation,
        8,
      );
      expect(
        const PokemonIndexEntry(
          id: 905,
          name: 'enamorus',
          detailUrl: '',
        ).generation,
        8,
      );
      expect(
        const PokemonIndexEntry(
          id: 906,
          name: 'sprigatito',
          detailUrl: '',
        ).generation,
        9,
      );
      expect(
        const PokemonIndexEntry(
          id: 1025,
          name: 'pecharunt',
          detailUrl: '',
        ).generation,
        9,
      );
      expect(
        const PokemonIndexEntry(
          id: 10001,
          name: 'deoxys-attack',
          detailUrl: '',
        ).generation,
        0,
      );
    });

    test('alternate form properties and formatted dex numbers', () {
      const canonical = PokemonIndexEntry(
        id: 6,
        name: 'charizard',
        detailUrl: 'https://pokeapi.co/api/v2/pokemon/6/',
        types: [PokemonType.fire, PokemonType.flying],
      );

      expect(canonical.isAlternateForm, isFalse);
      expect(canonical.dexNumberDisplay, '#0006');
      expect(canonical.formBadgeText, isNull);
      expect(canonical.effectiveSpeciesGeneration, 1);
      expect(canonical.effectiveIntroductionGeneration, 1);

      const mega = PokemonIndexEntry(
        id: 10034,
        name: 'charizard-mega-x',
        detailUrl: 'https://pokeapi.co/api/v2/pokemon/10034/',
        parentSpeciesId: 6,
        parentSpeciesName: 'charizard',
        formCategory: PokemonFormCategory.mega,
        introductionGeneration: 6,
        speciesGeneration: 1,
      );

      expect(mega.isAlternateForm, isTrue);
      expect(mega.dexNumberDisplay, '#0006');
      expect(mega.formBadgeText, 'MEGA X');
      expect(mega.effectiveSpeciesGeneration, 1);
      expect(mega.effectiveIntroductionGeneration, 6);
      expect(mega.displayName, 'Mega Charizard X');
    });

    test('copyWith clears nullable fields through the sentinel', () {
      const form = PokemonIndexEntry(
        id: 10034,
        name: 'charizard-mega-x',
        detailUrl: '',
        customSpriteUrl: 'https://sprite',
        parentSpeciesId: 6,
        parentSpeciesName: 'charizard',
        formCategory: PokemonFormCategory.mega,
        regionalGroup: PokemonRegionalGroup.alola,
        introductionGeneration: 6,
        speciesGeneration: 1,
      );

      final cleared = form.copyWith(
        customSpriteUrl: null,
        parentSpeciesId: null,
        parentSpeciesName: null,
        regionalGroup: null,
        introductionGeneration: null,
        speciesGeneration: null,
      );

      expect(cleared.customSpriteUrl, isNull);
      expect(cleared.parentSpeciesId, isNull);
      expect(cleared.parentSpeciesName, isNull);
      expect(cleared.regionalGroup, isNull);
      expect(cleared.introductionGeneration, isNull);
      expect(cleared.speciesGeneration, isNull);
      expect(cleared.formCategory, PokemonFormCategory.mega);
    });

    test('equality tracks the parent fields its summary carries', () {
      const withoutParent = PokemonIndexEntry(
        id: 6,
        name: 'charizard',
        detailUrl: '',
      );
      const withParent = PokemonIndexEntry(
        id: 6,
        name: 'charizard',
        detailUrl: '',
        parentSpeciesId: 6,
        parentSpeciesName: 'charizard',
      );

      expect(withoutParent, isNot(withParent));
      expect(withoutParent.summary, isNot(withParent.summary));
      expect(withoutParent.summary.parentSpeciesId, isNull);
      expect(withParent.summary.parentSpeciesId, 6);
    });

    test(
      'equality tracks raw generation fields consistently with copyWith',
      () {
        const inferred = PokemonIndexEntry(
          id: 6,
          name: 'charizard',
          detailUrl: '',
        );
        const explicit = PokemonIndexEntry(
          id: 6,
          name: 'charizard',
          detailUrl: '',
          introductionGeneration: 1,
          speciesGeneration: 1,
        );

        expect(inferred, isNot(explicit));
      },
    );

    test('resolves regional badge from slug when regionalGroup is unset', () {
      const entry = PokemonIndexEntry(
        id: 10103,
        name: 'vulpix-alola',
        detailUrl: '',
        formCategory: PokemonFormCategory.regional,
      );

      expect(entry.formBadgeText, 'ALOLA');
    });
  });
}
