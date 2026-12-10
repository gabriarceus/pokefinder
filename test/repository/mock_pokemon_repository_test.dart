import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import 'package:pokefinder/src/4_repository/repositories/mock_pokemon_repository.dart';

void main() {
  group('MockPokemonRepository', () {
    late MockPokemonRepository repository;

    setUp(() {
      repository = MockPokemonRepository();
    });

    test('validates the requested name or id', () async {
      final result = await repository.getPokemon('   ');

      expect(
        result,
        isA<Err<Pokemon, PokemonFailure>>().having(
          (e) => e.failure,
          'failure',
          isA<BadRequestFailure>(),
        ),
      );
    });

    test('resolves the requested Pokemon by name and numeric id', () async {
      final pikachu = await repository.getPokemon('pikachu');
      final numeric = await repository.getPokemon('25');

      final byName = (pikachu as Ok<Pokemon, PokemonFailure>).value;
      final byId = (numeric as Ok<Pokemon, PokemonFailure>).value;
      expect(byName.id, 25);
      expect(byName.name, 'pikachu');
      expect(byName.type1, PokemonType.electric);
      expect(byName.height, 4);
      expect(byName.weight, 60);
      expect(byName.sprite, contains('/official-artwork/25.png'));
      expect(byName.sprites.homeDefault, contains('/other/home/25.png'));
      expect(byId, byName);
    });

    test('reports an unknown Pokemon as not found', () async {
      final result = await repository.getPokemon('missingno');

      expect(
        result,
        isA<Err<Object?, PokemonFailure>>().having(
          (e) => e.failure,
          'failure',
          isA<PokemonNotFoundFailure>(),
        ),
      );
    });

    test('exposes an alternate form with its own types and URL', () async {
      final result = await repository.getPokemon('venusaur-mega');
      final venusaur = (result as Ok<Pokemon, PokemonFailure>).value;

      expect(venusaur.id, 10033);
      expect(venusaur.speciesName, 'venusaur');
      expect(venusaur.isDefault, isFalse);
      expect(venusaur.forms.map((form) => form.name), [
        'venusaur',
        'venusaur-mega',
      ]);
      expect(venusaur.forms.last.url, contains('/pokemon/venusaur-mega'));
      expect(venusaur.forms.last.type1, PokemonType.grass);
      expect(venusaur.forms.first.type1, isNull);
    });

    test('resolves form details from the requested URL', () async {
      final result = await repository.getFormDetails(
        'https://pokeapi.co/api/v2/pokemon/venusaur-mega/',
      );
      final details = (result as Ok<PokemonFormDetails, PokemonFailure>).value;

      expect(details.id, 10033);
      expect(details.name, 'venusaur-mega');
      expect(details.type1, PokemonType.grass);
    });

    test('resolves every ability used by the catalog', () async {
      for (final ability in [
        'overgrow',
        'chlorophyll',
        'blaze',
        'static',
        'lightning-rod',
        'thick-fat',
      ]) {
        final result = await repository.getAbilityDetail(ability);
        expect(result.isOk, isTrue, reason: ability);
      }
    });

    test('resolves the requested ability by name or URL', () async {
      final byName = await repository.getAbilityDetail('chlorophyll');
      final byUrl = await repository.getAbilityDetail(
        'https://pokeapi.co/api/v2/ability/65/',
      );

      expect(
        (byName as Ok<AbilityDetail, PokemonFailure>).value.name,
        'chlorophyll',
      );
      expect(
        (byUrl as Ok<AbilityDetail, PokemonFailure>).value.name,
        'overgrow',
      );
    });

    test('reports an unknown ability as not found', () async {
      final result = await repository.getAbilityDetail('unknown-ability');

      expect(
        result,
        isA<Err<Object?, PokemonFailure>>().having(
          (e) => e.failure,
          'failure',
          isA<PokemonNotFoundFailure>(),
        ),
      );
    });

    test('enriches the index with types and alternate-form lineage', () async {
      final result = await repository.getPokemonIndex();
      final index = (result as Ok<PokemonIndex, PokemonFailure>).value;
      final venusaur = index.entries.firstWhere(
        (entry) => entry.name == 'venusaur',
      );
      final mega = index.entries.firstWhere(
        (entry) => entry.name == 'venusaur-mega',
      );

      expect(venusaur.hasAlternateForms, isTrue);
      expect(venusaur.types, [PokemonType.grass, PokemonType.poison]);
      expect(mega.parentSpeciesId, 3);
      expect(mega.formCategory, PokemonFormCategory.mega);
    });

    test('returns every catalog id for a type', () async {
      final result = await repository.getPokemonIdsForType(PokemonType.grass);

      expect(
        (result as Ok<Set<int>, PokemonFailure>).value,
        containsAll(<int>{1, 2, 3, 10033}),
      );
    });

    test('reports an unknown form URL as not found', () async {
      final result = await repository.getFormDetails(
        'https://pokeapi.co/api/v2/pokemon/missingno/',
      );

      expect(
        result,
        isA<Err<Object?, PokemonFailure>>().having(
          (e) => e.failure,
          'failure',
          isA<PokemonNotFoundFailure>(),
        ),
      );
    });

    test('cache size drops to zero after clearing the cache', () async {
      final before = await repository.getCacheSize();

      await repository.clearCache();
      final after = await repository.getCacheSize();

      expect((before as Ok<int, PokemonFailure>).value, greaterThan(0));
      expect((after as Ok<int, PokemonFailure>).value, 0);
    });
  });
}
