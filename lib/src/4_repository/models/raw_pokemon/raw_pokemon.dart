import 'package:json_annotation/json_annotation.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon/raw_pokemon_attributes.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon/raw_sprites.dart';

part 'raw_pokemon.g.dart';

/// Pokémon repository (raw data)
/// This class is used to parse the JSON data from the API
/// into a [RawPokemon] object.
@JsonSerializable(createToJson: false)
class RawPokemon {
  const RawPokemon({
    required this.id,
    required this.name,
    required this.types,
    required this.sprites,
    required this.abilities,
    required this.stats,
    this.weight,
    this.height,
    this.cries,
    required this.baseExperience,
    required this.isDefault,
    required this.locationAreaEncounters,
    required this.gameIndices,
    required this.heldItems,
    required this.moves,
    required this.species,
  });

  final int id;
  final String name;
  final List<TypeContainer> types;
  final Sprites sprites;
  final List<AbilityContainer> abilities;
  final List<StatContainer> stats;

  /// PokeAPI v2 may send `null` for the cries of entries without audio files.
  final Cries? cries;

  /// In hectograms. PokeAPI v2 may send `null`.
  final double? weight;

  /// In decimetres. PokeAPI v2 may send `null`.
  final double? height;

  @JsonKey(name: 'base_experience')
  final int? baseExperience;

  @JsonKey(name: 'is_default')
  final bool isDefault;

  @JsonKey(name: 'location_area_encounters')
  final String locationAreaEncounters;

  @JsonKey(name: 'game_indices')
  final List<RawGameIndex> gameIndices;

  @JsonKey(name: 'held_items')
  final List<RawHeldItem> heldItems;

  final List<RawMoveContainer> moves;

  final NamedAPIResource species;

  factory RawPokemon.fromJson(Map<String, dynamic> json) =>
      _$RawPokemonFromJson(json);
}
