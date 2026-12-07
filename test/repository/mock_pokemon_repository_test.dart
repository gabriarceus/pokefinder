import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import 'package:pokefinder/src/4_repository/repositories/mock_pokemon_repository.dart';

void main() {
  group('MockPokemonRepository', () {
    late MockPokemonRepository repository;

    setUp(() {
      repository = MockPokemonRepository();
    });

    test('validates the requested PokemonName', () async {
      final result = await repository.getPokemon(PokemonName('   '));

      expect(result.isLeft(), isTrue);
      expect(
        result.fold((failure) => failure, (_) => null),
        isA<BadRequestFailure>(),
      );
    });

    test('resolves the requested Pokemon by name and numeric id', () async {
      final pikachu = await repository.getPokemon(PokemonName('pikachu'));
      final numeric = await repository.getPokemon(PokemonName('25'));

      final byName = pikachu.getOrElse(() => throw StateError('missing'));
      final byId = numeric.getOrElse(() => throw StateError('missing'));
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
      final result = await repository.getPokemon(PokemonName('missingno'));

      expect(result.isLeft(), isTrue);
      expect(
        result.fold((failure) => failure, (_) => null),
        isA<PokemonNotFoundFailure>(),
      );
    });

    test('exposes an alternate form with its own types and URL', () async {
      final result = await repository.getPokemon(PokemonName('venusaur-mega'));
      final venusaur = result.getOrElse(() => throw StateError('missing'));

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
      final details = result.getOrElse(() => throw StateError('missing'));

      expect(details.id, 10033);
      expect(details.name, 'venusaur-mega');
      expect(details.type1, PokemonType.grass);
      expect(details.artworkDefault, contains('/official-artwork/10033.png'));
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
        expect(result.isRight(), isTrue, reason: ability);
      }
    });

    test('resolves the requested ability by name or URL', () async {
      final byName = await repository.getAbilityDetail('chlorophyll');
      final byUrl = await repository.getAbilityDetail(
        'https://pokeapi.co/api/v2/ability/65/',
      );

      expect(
        byName.getOrElse(() => throw StateError('missing')).name,
        'chlorophyll',
      );
      expect(
        byUrl.getOrElse(() => throw StateError('missing')).name,
        'overgrow',
      );
    });

    test('reports an unknown ability as not found', () async {
      final result = await repository.getAbilityDetail('unknown-ability');

      expect(result.isLeft(), isTrue);
      expect(
        result.fold((failure) => failure, (_) => null),
        isA<PokemonNotFoundFailure>(),
      );
    });

    test('enriches the index with types and alternate-form lineage', () async {
      final result = await repository.getPokemonIndex();
      final index = result.getOrElse(() => throw StateError('missing index'));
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
        result.getOrElse(() => <int>{}),
        containsAll(<int>{1, 2, 3, 10033}),
      );
    });

    test('reports an unknown form URL as not found', () async {
      final result = await repository.getFormDetails(
        'https://pokeapi.co/api/v2/pokemon/missingno/',
      );

      expect(result.isLeft(), isTrue);
      expect(
        result.fold((failure) => failure, (_) => null),
        isA<PokemonNotFoundFailure>(),
      );
    });

    test('cache size drops to zero after clearing the cache', () async {
      final before = await repository.getCacheSize();

      await repository.clearCache();
      final after = await repository.getCacheSize();

      expect(before.getOrElse(() => -1), greaterThan(0));
      expect(after.getOrElse(() => -1), 0);
    });
  });
}
