import 'package:pokefinder/src/3_domain/entities/ability_detail.dart';
import 'package:pokefinder/src/3_domain/entities/evolution_chain.dart';
import 'package:pokefinder/src/3_domain/entities/move_detail.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_species.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_type.dart';
import 'package:pokefinder/src/3_domain/entities/result.dart';
import 'package:pokefinder/src/3_domain/failures/pokemon_failure.dart';

/// The Pokédex index, and whether it is an offline copy served after a
/// failed request.
typedef PokemonIndex = ({List<PokemonIndexEntry> entries, bool isStale});

abstract class IPokemonRepository {
  Future<Result<Pokemon, PokemonFailure>> getPokemon(String nameOrId);
  Future<Result<PokemonFormDetails, PokemonFailure>> getFormDetails(String url);
  Future<Result<List<PokemonEncounter>, PokemonFailure>> getEncounters(
    String url,
  );
  Future<Result<PokemonIndex, PokemonFailure>> getPokemonIndex({
    bool forceRefresh = false,
  });
  Future<Result<Set<int>, PokemonFailure>> getPokemonIdsForType(
    PokemonType type,
  );
  Future<Result<MoveDetail, PokemonFailure>> getMoveDetail(String name);
  Future<Result<PokemonSpecies, PokemonFailure>> getPokemonSpecies(String url);
  Future<Result<EvolutionChain, PokemonFailure>> getEvolutionChain(String url);
  Future<Result<AbilityDetail, PokemonFailure>> getAbilityDetail(String name);
  Future<Result<void, PokemonFailure>> clearCache();
  Future<Result<int, PokemonFailure>> getCacheSize();
}
