import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

const _spriteRoot =
    'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon';
const _cryRoot =
    'https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon';

const _formNamesBySpecies = <String, List<String>>{
  'venusaur': ['venusaur', 'venusaur-mega'],
};

const _grassAbilities = [
  PokemonAbility(name: 'overgrow', isHidden: false),
  PokemonAbility(name: 'chlorophyll', isHidden: true),
];

final List<Pokemon> _pokemon = [
  _buildPokemon(
    id: 1,
    name: 'bulbasaur',
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 7,
    weight: 69,
    stats: const [45, 49, 49, 65, 65, 45],
    baseExperience: 64,
    abilities: _grassAbilities,
  ),
  _buildPokemon(
    id: 2,
    name: 'ivysaur',
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 10,
    weight: 130,
    stats: const [60, 62, 63, 80, 80, 60],
    baseExperience: 142,
    abilities: _grassAbilities,
  ),
  _buildPokemon(
    id: 3,
    name: 'venusaur',
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 20,
    weight: 1000,
    stats: const [80, 82, 83, 100, 100, 80],
    baseExperience: 236,
    abilities: _grassAbilities,
  ),
  _buildPokemon(
    id: 10033,
    name: 'venusaur-mega',
    speciesName: 'venusaur',
    speciesId: 3,
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 24,
    weight: 1555,
    stats: const [80, 100, 123, 122, 120, 80],
    baseExperience: 281,
    gameIndices: const [],
    abilities: const [PokemonAbility(name: 'thick-fat', isHidden: false)],
  ),
  _buildPokemon(
    id: 4,
    name: 'charmander',
    type1: PokemonType.fire,
    height: 6,
    weight: 85,
    stats: const [39, 52, 43, 60, 50, 65],
    baseExperience: 62,
    abilities: const [PokemonAbility(name: 'blaze', isHidden: false)],
  ),
  _buildPokemon(
    id: 25,
    name: 'pikachu',
    type1: PokemonType.electric,
    height: 4,
    weight: 60,
    stats: const [35, 55, 40, 50, 50, 90],
    baseExperience: 112,
    abilities: const [
      PokemonAbility(name: 'static', isHidden: false),
      PokemonAbility(name: 'lightning-rod', isHidden: true),
    ],
  ),
];

final List<AbilityDetail> _abilities = [
  _ability(
    65,
    'overgrow',
    'Powers up Grass-type moves when HP is low.',
    'Potenzia le mosse di tipo Erba quando i PS sono bassi.',
  ),
  _ability(
    34,
    'chlorophyll',
    'Boosts Speed in harsh sunlight.',
    'Aumenta la Velocità sotto il sole intenso.',
  ),
  _ability(
    66,
    'blaze',
    'Powers up Fire-type moves when HP is low.',
    'Potenzia le mosse di tipo Fuoco quando i PS sono bassi.',
  ),
  _ability(
    9,
    'static',
    'Contact with the Pokémon may cause paralysis.',
    'Il contatto con il Pokémon può causare paralisi.',
  ),
  _ability(
    31,
    'lightning-rod',
    'Draws in Electric-type moves to boost Special Attack.',
    'Attira le mosse di tipo Elettro e aumenta l’Attacco Speciale.',
  ),
  _ability(
    47,
    'thick-fat',
    'Halves damage from Fire-type and Ice-type moves.',
    'Dimezza i danni delle mosse di tipo Fuoco e Ghiaccio.',
  ),
];

AbilityDetail _ability(int id, String name, String en, String it) {
  final text = {'en': en, 'it': it};
  return AbilityDetail(
    id: id,
    name: name,
    flavorTexts: text,
    effects: text,
    shortEffects: text,
  );
}

/// Dev-flavor repository backed by a small fixed catalog.
///
/// Mirrors [PokemonRepositoryImpl] for lookups, alternate forms, enriched index
/// and cache size; species and evolution chains return fixed fixtures.
@LazySingleton(as: IPokemonRepository, env: [Environment.dev])
class MockPokemonRepository implements IPokemonRepository {
  int _cacheSizeBytes = 512 * 1024;

  @override
  Future<Either<PokemonFailure, Pokemon>> getPokemon(PokemonName name) {
    return name.value.fold<Future<Either<PokemonFailure, Pokemon>>>(
      (failure) async => left(failure),
      (canonical) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        final pokemon = _find(canonical);
        return pokemon == null
            ? left(const PokemonNotFoundFailure())
            : right(pokemon);
      },
    );
  }

  @override
  Future<Either<PokemonFailure, PokemonFormDetails>> getFormDetails(
    String url,
  ) async {
    final pokemon = _find(_canonicalFromUrl(url));
    if (pokemon == null) return left(const PokemonNotFoundFailure());

    final artworkDefault =
        pokemon.sprites.artworkDefault ??
        PokeApiUrlHelper.officialArtworkUrl(pokemon.id);
    final artworkShiny =
        pokemon.sprites.artworkShiny ??
        PokeApiUrlHelper.officialArtworkUrl(pokemon.id, shiny: true);
    return right(
      PokemonFormDetails(
        id: pokemon.id,
        name: pokemon.name,
        type1: pokemon.type1,
        type2: pokemon.type2,
        spriteDefault: pokemon.sprites.frontDefault ?? artworkDefault,
        spriteShiny: pokemon.sprites.frontShiny ?? artworkShiny,
        artworkDefault: artworkDefault,
        artworkShiny: artworkShiny,
      ),
    );
  }

  @override
  Future<Either<PokemonFailure, List<PokemonEncounter>>> getEncounters(
    String url,
  ) async => const Right([
    PokemonEncounter(
      rawLocationAreaName: 'kanto-route-1-area',
      versions: ['red', 'blue'],
    ),
  ]);

  @override
  Future<Either<PokemonFailure, PokemonIndex>> getPokemonIndex({
    bool forceRefresh = false,
  }) async => Right((
    isStale: false,
    entries: PokemonFormClassifier.enrichEntries([
      for (final pokemon in _pokemon)
        PokemonIndexEntry(
          id: pokemon.id,
          name: pokemon.name,
          detailUrl: PokeApiUrlHelper.pokemonUrl(pokemon.name),
          types: [
            if (pokemon.type1 != null) pokemon.type1!,
            if (pokemon.type2 != null) pokemon.type2!,
          ],
        ),
    ]),
  ));

  @override
  Future<Either<PokemonFailure, Set<int>>> getPokemonIdsForType(
    PokemonType type,
  ) async => Right({
    for (final pokemon in _pokemon)
      if (pokemon.type1 == type || pokemon.type2 == type) pokemon.id,
  });

  @override
  Future<Either<PokemonFailure, MoveDetail>> getMoveDetail(String name) async =>
      Right(
        MoveDetail(
          id: 1,
          name: name,
          accuracy: 100,
          power: 40,
          pp: 35,
          type: PokemonType.normal,
          damageClass: DamageClass.physical,
          flavorTexts: const {
            'en': 'Pounds with forelegs or tail.',
            'it': 'Colpisce il bersaglio con la coda o le zampe anteriori.',
          },
        ),
      );

  @override
  Future<Either<PokemonFailure, PokemonSpecies>> getPokemonSpecies(
    String url,
  ) async => const Right(
    PokemonSpecies(
      id: 1,
      name: 'bulbasaur',
      flavorTexts: [
        PokemonSpeciesFlavorText(
          text:
              'A strange seed was planted on its back at birth. The plant sprouts and grows with this Pokémon.',
          language: 'en',
          version: 'red',
        ),
        PokemonSpeciesFlavorText(
          text:
              'Alla nascita gli è stato piantato un seme strano sul dorso. Il seme cresce insieme al corpo.',
          language: 'it',
          version: 'sword',
        ),
      ],
      genera: {'en': 'Seed Pokémon', 'it': 'Pokémon Seme'},
      generation: 'generation-i',
      habitat: 'grassland',
      captureRate: 45,
      baseHappiness: 50,
      evolutionChainUrl: 'https://pokeapi.co/api/v2/evolution-chain/1/',
    ),
  );

  @override
  Future<Either<PokemonFailure, EvolutionChain>> getEvolutionChain(
    String url,
  ) async => Right(
    EvolutionChain(
      id: 1,
      root: EvolutionNode(
        speciesId: 1,
        speciesName: 'bulbasaur',
        spriteUrl: PokeApiUrlHelper.officialArtworkUrl(1),
        evolvesTo: [
          EvolutionNode(
            speciesId: 2,
            speciesName: 'ivysaur',
            spriteUrl: PokeApiUrlHelper.officialArtworkUrl(2),
            triggers: const [
              EvolutionTriggerDetail(
                triggerType: EvolutionTriggerType.levelUp,
                minLevel: 16,
              ),
            ],
            evolvesTo: [
              EvolutionNode(
                speciesId: 3,
                speciesName: 'venusaur',
                spriteUrl: PokeApiUrlHelper.officialArtworkUrl(3),
                triggers: const [
                  EvolutionTriggerDetail(
                    triggerType: EvolutionTriggerType.levelUp,
                    minLevel: 32,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Future<Either<PokemonFailure, AbilityDetail>> getAbilityDetail(
    String name,
  ) async {
    final canonical = _canonicalFromUrl(name);
    for (final ability in _abilities) {
      if (ability.name == canonical || ability.id.toString() == canonical) {
        return right(ability);
      }
    }
    return left(const PokemonNotFoundFailure());
  }

  @override
  Future<Either<PokemonFailure, Unit>> clearCache() async {
    _cacheSizeBytes = 0;
    return const Right(unit);
  }

  @override
  Future<Either<PokemonFailure, int>> getCacheSize() async =>
      Right(_cacheSizeBytes);

  static Pokemon? _find(String canonical) {
    for (final pokemon in _pokemon) {
      if (pokemon.name == canonical || pokemon.id.toString() == canonical) {
        return pokemon;
      }
    }
    return null;
  }

  static String _canonicalFromUrl(String url) {
    final trimmed = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    final lastSlash = trimmed.lastIndexOf('/');
    return lastSlash == -1 ? trimmed : trimmed.substring(lastSlash + 1);
  }
}

Pokemon _buildPokemon({
  required int id,
  required String name,
  String? speciesName,
  int? speciesId,
  required PokemonType type1,
  PokemonType? type2,
  required double height,
  required double weight,
  required List<int> stats,
  required int baseExperience,
  List<PokemonAbility> abilities = const [],
  List<String> gameIndices = const ['red', 'blue'],
}) {
  final species = speciesName ?? name;
  final formNames = _formNamesBySpecies[species] ?? [name];
  final artworkDefault = PokeApiUrlHelper.officialArtworkUrl(id);
  return Pokemon(
    id: id,
    name: name,
    sprite: artworkDefault,
    weight: weight,
    height: height,
    type1: type1,
    type2: type2,
    cry: '$_cryRoot/latest/$id.ogg',
    stats: stats,
    baseExperience: baseExperience,
    isDefault: name == species,
    locationAreaEncounters: PokeApiUrlHelper.pokemonUrl('$id/encounters'),
    cryLegacy: '$_cryRoot/legacy/$id.ogg',
    forms: [
      for (final formName in formNames)
        PokemonForm(
          name: formName,
          url: PokeApiUrlHelper.pokemonUrl(formName),
          type1: formName == name ? type1 : null,
          type2: formName == name ? type2 : null,
        ),
    ],
    gameIndices: gameIndices,
    speciesName: species,
    speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/${speciesId ?? id}/',
    sprites: PokemonSprites(
      frontDefault: '$_spriteRoot/$id.png',
      backDefault: '$_spriteRoot/back/$id.png',
      frontShiny: '$_spriteRoot/shiny/$id.png',
      backShiny: '$_spriteRoot/back/shiny/$id.png',
      artworkDefault: artworkDefault,
      artworkShiny: PokeApiUrlHelper.officialArtworkUrl(id, shiny: true),
      homeDefault: '$_spriteRoot/other/home/$id.png',
      homeShiny: '$_spriteRoot/other/home/shiny/$id.png',
    ),
    abilities: abilities,
    heldItems: const [],
    moves: const [],
  );
}
