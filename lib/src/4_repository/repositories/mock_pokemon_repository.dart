import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Root of the pixel sprite assets used by the mock catalog.
const _spriteRoot =
    'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon';

/// Root of the cry assets used by the mock catalog.
const _cryRoot =
    'https://raw.githubusercontent.com/PokeAPI/cries/main/cries/pokemon';

/// Alternate forms of each mock species, so form lists behave like PokeAPI.
const _formNamesBySpecies = <String, List<String>>{
  'bulbasaur': ['bulbasaur'],
  'ivysaur': ['ivysaur'],
  'venusaur': ['venusaur', 'venusaur-mega'],
  'charmander': ['charmander'],
  'pikachu': ['pikachu'],
};

/// Fixed dev catalog, including one alternate form.
final List<Pokemon> _pokemon = [
  _buildPokemon(
    id: 1,
    name: 'bulbasaur',
    speciesName: 'bulbasaur',
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 7,
    weight: 69,
    stats: const [45, 49, 49, 65, 65, 45],
    baseExperience: 64,
    gameIndices: const ['red', 'blue'],
    abilities: const [
      PokemonAbility(name: 'overgrow', isHidden: false),
      PokemonAbility(name: 'chlorophyll', isHidden: true),
    ],
  ),
  _buildPokemon(
    id: 2,
    name: 'ivysaur',
    speciesName: 'ivysaur',
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 10,
    weight: 130,
    stats: const [60, 62, 63, 80, 80, 60],
    baseExperience: 142,
    gameIndices: const ['red', 'blue'],
    abilities: const [
      PokemonAbility(name: 'overgrow', isHidden: false),
      PokemonAbility(name: 'chlorophyll', isHidden: true),
    ],
  ),
  _buildPokemon(
    id: 3,
    name: 'venusaur',
    speciesName: 'venusaur',
    type1: PokemonType.grass,
    type2: PokemonType.poison,
    height: 20,
    weight: 1000,
    stats: const [80, 82, 83, 100, 100, 80],
    baseExperience: 236,
    gameIndices: const ['red', 'blue'],
    abilities: const [
      PokemonAbility(name: 'overgrow', isHidden: false),
      PokemonAbility(name: 'chlorophyll', isHidden: true),
    ],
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
    abilities: const [PokemonAbility(name: 'thick-fat', isHidden: false)],
  ),
  _buildPokemon(
    id: 4,
    name: 'charmander',
    speciesName: 'charmander',
    type1: PokemonType.fire,
    height: 6,
    weight: 85,
    stats: const [39, 52, 43, 60, 50, 65],
    baseExperience: 62,
    gameIndices: const ['red', 'blue'],
    abilities: const [PokemonAbility(name: 'blaze', isHidden: false)],
  ),
  _buildPokemon(
    id: 25,
    name: 'pikachu',
    speciesName: 'pikachu',
    type1: PokemonType.electric,
    height: 4,
    weight: 60,
    stats: const [35, 55, 40, 50, 50, 90],
    baseExperience: 112,
    gameIndices: const ['red', 'blue'],
    abilities: const [
      PokemonAbility(name: 'static', isHidden: false),
      PokemonAbility(name: 'lightning-rod', isHidden: true),
    ],
  ),
];

/// Abilities returned by [MockPokemonRepository.getAbilityDetail].
const _abilities = <String, AbilityDetail>{
  'overgrow': AbilityDetail(
    id: 65,
    name: 'overgrow',
    flavorTexts: {
      'en': 'Ups GRASS moves in a pinch.',
      'it': 'Potenzia le mosse di tipo Erba in situazioni critiche.',
    },
    effects: {
      'en':
          'When this Pokémon has 1/3 or less of its HP remaining, its Grass-type moves inflict 1.5× as much regular damage.',
      'it':
          'Quando i PS sono a 1/3 o meno, la potenza delle mosse di tipo Erba aumenta del 50%.',
    },
    shortEffects: {
      'en':
          'Strengthens Grass moves to inflict 1.5× damage at 1/3 max HP or less.',
      'it': 'Potenzia le mosse di tipo Erba quando i PS scendono sotto 1/3.',
    },
  ),
  'chlorophyll': AbilityDetail(
    id: 34,
    name: 'chlorophyll',
    flavorTexts: {
      'en': 'Boosts the Pokémon’s Speed stat in harsh sunlight.',
      'it': 'Aumenta la Velocità sotto il sole intenso.',
    },
    effects: {
      'en': 'Doubles the Pokémon’s Speed stat in harsh sunlight.',
      'it': 'Raddoppia la Velocità sotto il sole intenso.',
    },
    shortEffects: {
      'en': 'Doubles Speed in harsh sunlight.',
      'it': 'Raddoppia la Velocità sotto il sole intenso.',
    },
  ),
  'blaze': AbilityDetail(
    id: 66,
    name: 'blaze',
    flavorTexts: {
      'en': 'Powers up Fire-type moves in a pinch.',
      'it': 'Potenzia le mosse di tipo Fuoco in situazioni critiche.',
    },
    effects: {
      'en':
          'When this Pokémon has 1/3 or less of its HP remaining, its Fire-type moves inflict 1.5× as much regular damage.',
      'it':
          'Quando i PS sono a 1/3 o meno, la potenza delle mosse di tipo Fuoco aumenta del 50%.',
    },
    shortEffects: {
      'en': 'Powers up Fire moves in a pinch.',
      'it': 'Potenzia le mosse di tipo Fuoco in situazioni critiche.',
    },
  ),
  'static': AbilityDetail(
    id: 9,
    name: 'static',
    flavorTexts: {
      'en': 'Contact with the Pokémon may cause paralysis.',
      'it': 'Il contatto con il Pokémon può causare paralisi.',
    },
    effects: {
      'en':
          'When a Pokémon makes contact with this Pokémon, it has a 30% chance of being paralyzed.',
      'it':
          'Se un Pokémon entra in contatto, ha il 30% di probabilità di rimanere paralizzato.',
    },
    shortEffects: {
      'en': 'May paralyze on contact.',
      'it': 'Può paralizzare al contatto.',
    },
  ),
  'lightning-rod': AbilityDetail(
    id: 31,
    name: 'lightning-rod',
    flavorTexts: {
      'en': 'Draws in all Electric-type moves to boost Special Attack.',
      'it': 'Attira le mosse di tipo Elettro e ne aumenta l’Attacco Speciale.',
    },
    effects: {
      'en':
          'All Electric-type moves target this Pokémon and boost its Special Attack instead of dealing damage.',
      'it':
          'Tutte le mosse di tipo Elettro colpiscono questo Pokémon e ne aumentano l’Attacco Speciale.',
    },
    shortEffects: {
      'en': 'Draws Electric moves and boosts Special Attack.',
      'it': 'Attira le mosse Elettro e aumenta l’Attacco Speciale.',
    },
  ),
  'thick-fat': AbilityDetail(
    id: 47,
    name: 'thick-fat',
    flavorTexts: {
      'en': 'Reduces damage from Fire and Ice-type moves.',
      'it': 'Riduce i danni delle mosse di tipo Fuoco e Ghiaccio.',
    },
    effects: {
      'en':
          'Halves the damage from Fire-type and Ice-type moves against this Pokémon.',
      'it':
          'Dimezza i danni delle mosse di tipo Fuoco e Ghiaccio subiti da questo Pokémon.',
    },
    shortEffects: {
      'en': 'Halves Fire and Ice damage.',
      'it': 'Dimezza i danni di Fuoco e Ghiaccio.',
    },
  ),
};

/// A repository for the `dev` flavor backed by a small fixed catalog.
///
/// It mirrors [PokemonRepositoryImpl] where the UI can observe it: names are
/// validated, requests resolve against the catalog (including one alternate
/// form), abilities are looked up by name or URL, the index is enriched like
/// the live one, and [getCacheSize] follows [clearCache].
///
/// Species and evolution-chain payloads are fixed fixtures, so they are not
/// resolved per Pokémon like the live repository does.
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
  ) async {
    return const Right([
      PokemonEncounter(
        rawLocationAreaName: 'kanto-route-1-area',
        versions: ['red', 'blue'],
      ),
    ]);
  }

  @override
  Future<Either<PokemonFailure, PokemonIndex>> getPokemonIndex({
    bool forceRefresh = false,
  }) async {
    return Right((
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
  }

  @override
  Future<Either<PokemonFailure, Set<int>>> getPokemonIdsForType(
    PokemonType type,
  ) async {
    return Right({
      for (final pokemon in _pokemon)
        if (pokemon.type1 == type || pokemon.type2 == type) pokemon.id,
    });
  }

  @override
  Future<Either<PokemonFailure, MoveDetail>> getMoveDetail(String name) async {
    return Right(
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
  }

  @override
  Future<Either<PokemonFailure, PokemonSpecies>> getPokemonSpecies(
    String url,
  ) async {
    return const Right(
      PokemonSpecies(
        id: 1,
        name: 'bulbasaur',
        flavorTexts: [
          PokemonSpeciesFlavorText(
            text:
                'A strange seed was planted on its back at birth. The plant sprouts and grows with this POKéMON.',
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
  }

  @override
  Future<Either<PokemonFailure, EvolutionChain>> getEvolutionChain(
    String url,
  ) async {
    return const Right(
      EvolutionChain(
        id: 1,
        root: EvolutionNode(
          speciesId: 1,
          speciesName: 'bulbasaur',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/1/',
          spriteUrl:
              'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/1.png',
          evolvesTo: [
            EvolutionNode(
              speciesId: 2,
              speciesName: 'ivysaur',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/2/',
              spriteUrl:
                  'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/2.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.levelUp,
                  minLevel: 16,
                ),
              ],
              evolvesTo: [
                EvolutionNode(
                  speciesId: 3,
                  speciesName: 'venusaur',
                  speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/3/',
                  spriteUrl:
                      'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/3.png',
                  triggers: [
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
  }

  @override
  Future<Either<PokemonFailure, AbilityDetail>> getAbilityDetail(
    String name,
  ) async {
    final canonical = _canonicalFromUrl(name);
    for (final ability in _abilities.values) {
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
  Future<Either<PokemonFailure, int>> getCacheSize() async {
    return Right(_cacheSizeBytes);
  }

  /// The catalog entry whose name or numeric id matches [canonical].
  static Pokemon? _find(String canonical) {
    for (final pokemon in _pokemon) {
      if (pokemon.name == canonical || pokemon.id.toString() == canonical) {
        return pokemon;
      }
    }
    return null;
  }

  /// Last path segment of [url], so both `overgrow` and `/ability/65/` work.
  static String _canonicalFromUrl(String url) {
    final trimmed = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    final lastSlash = trimmed.lastIndexOf('/');
    return lastSlash == -1 ? trimmed : trimmed.substring(lastSlash + 1);
  }
}

/// Builds a catalog entry with the same derived URLs as the live repository.
Pokemon _buildPokemon({
  required int id,
  required String name,
  required String speciesName,
  int? speciesId,
  required PokemonType type1,
  PokemonType? type2,
  required double height,
  required double weight,
  required List<int> stats,
  required int baseExperience,
  List<PokemonAbility> abilities = const [],
  List<String> gameIndices = const [],
}) {
  final formNames = _formNamesBySpecies[speciesName] ?? [name];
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
    isDefault: name == speciesName,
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
    speciesName: speciesName,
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
