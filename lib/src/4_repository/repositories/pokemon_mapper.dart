import 'package:pokefinder/src/3_domain/domain.dart';
import 'package:pokefinder/src/4_repository/models/raw_ability_detail/raw_ability_detail.dart';
import 'package:pokefinder/src/4_repository/models/raw_encounter/raw_encounter.dart';
import 'package:pokefinder/src/4_repository/models/raw_evolution_chain/raw_evolution_chain.dart';
import 'package:pokefinder/src/4_repository/models/raw_form_details/raw_form_details.dart';
import 'package:pokefinder/src/4_repository/models/raw_move_detail/raw_move_detail.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon/raw_pokemon.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon_species/raw_pokemon_species.dart';

typedef RawJson = Map<String, dynamic>;

/// Resolves the [PokemonType] referenced by a PokeAPI type [typeUrl], or null
/// when the URL points outside the known set.
PokemonType? typeFromApiUrl(String typeUrl) =>
    PokemonType.fromId(PokeApiUrlHelper.extractId(typeUrl));

/// Maps a [RawPokemon] payload into a domain [Pokemon] entity.
Pokemon mapRawPokemon(
  RawPokemon rawPokemon, {
  required bool isStale,
  required List<PokemonIndexEntry>? catalog,
}) {
  if (rawPokemon.types.isEmpty) {
    throw FormatException(
      'Pokemon "${rawPokemon.name}" has no types specified.',
    );
  }

  final type1 = typeFromApiUrl(rawPokemon.types.first.type.url);
  final type2 = rawPokemon.types.length > 1
      ? typeFromApiUrl(rawPokemon.types[1].type.url)
      : null;

  final statMap = <String, int>{
    for (final s in rawPokemon.stats) s.stat.name: s.baseStat,
  };
  final stats = [
    statMap['hp'] ?? 0,
    statMap['attack'] ?? 0,
    statMap['defense'] ?? 0,
    statMap['special-attack'] ?? 0,
    statMap['special-defense'] ?? 0,
    statMap['speed'] ?? 0,
  ];

  final abilities = rawPokemon.abilities
      .map((a) => PokemonAbility(name: a.ability.name, isHidden: a.isHidden))
      .toList();

  final heldItems = rawPokemon.heldItems
      .expand(
        (item) => item.versionDetails.map(
          (detail) => PokemonHeldItem(
            name: item.item.name,
            rarity: detail.rarity,
            version: detail.version.name,
          ),
        ),
      )
      .toList();

  final moves = rawPokemon.moves
      .expand(
        (m) => m.versionGroupDetails.map(
          (detail) => PokemonMove(
            name: m.move.name,
            levelLearnedAt: detail.levelLearnedAt,
            learnMethod: detail.moveLearnMethod.name,
            versionGroup: detail.versionGroup.name,
          ),
        ),
      )
      .toList();

  final rawSprites = rawPokemon.sprites;
  final artwork = rawSprites.other?.officialArtwork;
  final home = rawSprites.other?.home;
  final sprites = PokemonSprites(
    frontDefault: rawSprites.frontDefault,
    backDefault: rawSprites.backDefault,
    frontShiny: rawSprites.frontShiny,
    backShiny: rawSprites.backShiny,
    frontFemale: rawSprites.frontFemale,
    backFemale: rawSprites.backFemale,
    frontShinyFemale: rawSprites.frontShinyFemale,
    backShinyFemale: rawSprites.backShinyFemale,
    artworkDefault: artwork?.frontDefault,
    artworkShiny: artwork?.frontShiny,
    homeDefault: home?.frontDefault,
    homeFemale: home?.frontFemale,
    homeShiny: home?.frontShiny,
    homeShinyFemale: home?.frontShinyFemale,
  );

  return Pokemon(
    id: rawPokemon.id,
    name: rawPokemon.name,
    sprite: SpriteGalleryHelper.resolvePrimarySprite(
      artworkDefault: sprites.artworkDefault,
      frontDefault: sprites.frontDefault,
      frontShiny: sprites.frontShiny,
      backDefault: sprites.backDefault,
    ),
    weight: rawPokemon.weight ?? 0.0,
    height: rawPokemon.height ?? 0.0,
    type1: type1,
    type2: type2,
    cry: rawPokemon.cries?.latest ?? '',
    stats: stats,
    baseExperience: rawPokemon.baseExperience,
    isDefault: rawPokemon.isDefault,
    locationAreaEncounters: rawPokemon.locationAreaEncounters,
    cryLegacy: rawPokemon.cries?.legacy,
    gameIndices: rawPokemon.gameIndices.map((gi) => gi.version.name).toList(),
    speciesName: rawPokemon.species.name,
    speciesUrl: rawPokemon.species.url,
    sprites: sprites,
    abilities: abilities,
    heldItems: heldItems,
    moves: moves,
    forms: _formsFor(rawPokemon, catalog, type1, type2),
    isStale: isStale,
  );
}

List<PokemonForm> _formsFor(
  RawPokemon raw,
  List<PokemonIndexEntry>? catalog,
  PokemonType? type1,
  PokemonType? type2,
) {
  final parentId =
      catalog
          ?.where((entry) => entry.name == raw.name)
          .firstOrNull
          ?.effectiveParentSpeciesId ??
      0;
  final forms = [
    if (catalog != null && parentId > 0)
      for (final entry in catalog)
        if (entry.effectiveParentSpeciesId == parentId &&
            entry.formCategory != PokemonFormCategory.cosmetic)
          entry.name == raw.name
              ? PokemonForm(
                  name: entry.name,
                  url: entry.detailUrl,
                  type1: type1,
                  type2: type2,
                )
              : PokemonForm(name: entry.name, url: entry.detailUrl),
  ];
  if (forms.isNotEmpty) return forms;
  return [
    PokemonForm(
      name: raw.name,
      url: PokeApiUrlHelper.pokemonUrl('${raw.id}'),
      type1: type1,
      type2: type2,
    ),
  ];
}

PokemonFormDetails mapRawFormDetails(RawJson json) {
  final raw = RawFormDetails.fromJson(json);
  if (raw.types.isEmpty) {
    throw FormatException('Form "${raw.name}" has no types specified.');
  }

  final type1 = typeFromApiUrl(raw.types.first.type.url);
  final type2 = raw.types.length > 1
      ? typeFromApiUrl(raw.types[1].type.url)
      : null;
  final artworkDefault = PokeApiUrlHelper.officialArtworkUrl(raw.id);
  final artworkShiny = PokeApiUrlHelper.officialArtworkUrl(raw.id, shiny: true);
  return PokemonFormDetails(
    id: raw.id,
    name: raw.name,
    type1: type1,
    type2: type2,
    spriteDefault: raw.sprites.frontDefault ?? artworkDefault,
    spriteShiny: raw.sprites.frontShiny ?? artworkShiny,
    artworkDefault: artworkDefault,
    artworkShiny: artworkShiny,
  );
}

List<PokemonEncounter> mapRawEncounters(List<dynamic> json) {
  return json.map((item) {
    final encounter = RawEncounter.fromJson(item as RawJson);
    return PokemonEncounter(
      rawLocationAreaName: encounter.locationArea.name,
      versions: encounter.versionDetails.map((d) => d.version.name).toList(),
    );
  }).toList();
}

List<PokemonIndexEntry> mapRawIndexEntries(RawJson json) {
  final entries = <PokemonIndexEntry>[];
  for (final raw in json['results'] as List<dynamic>) {
    final map = raw as RawJson;
    final name = map['name'] as String? ?? '';
    final url = map['url'] as String? ?? '';
    final id = PokeApiUrlHelper.extractId(url);
    if (id > 0 && name.isNotEmpty) {
      entries.add(PokemonIndexEntry(id: id, name: name, detailUrl: url));
    }
  }
  return PokemonFormClassifier.enrichEntries(entries);
}

Set<int> mapRawPokemonIdsForType(RawJson json) {
  final ids = <int>{};
  for (final item in json['pokemon'] as List<dynamic>? ?? const []) {
    final pokemonMap = (item as RawJson)['pokemon'] as RawJson?;
    if (pokemonMap == null) continue;
    final id = PokeApiUrlHelper.extractId(pokemonMap['url'] as String? ?? '');
    if (id > 0) ids.add(id);
  }
  return ids;
}

MoveDetail mapRawMoveDetail(RawJson json) {
  final raw = RawMoveDetail.fromJson(json);
  final flavorTexts = <String, String>{};
  for (final entry in raw.flavorTextEntries) {
    flavorTexts.putIfAbsent(
      entry.language.name,
      () => TextNormalizer.cleanPokeApiText(entry.flavorText),
    );
  }
  return MoveDetail(
    id: raw.id,
    name: raw.name,
    accuracy: raw.accuracy,
    power: raw.power,
    pp: raw.pp,
    type: typeFromApiUrl(raw.type.url),
    damageClass: DamageClass.fromApiName(raw.damageClass.name),
    flavorTexts: flavorTexts,
  );
}

PokemonSpecies mapRawPokemonSpecies(RawJson json) {
  final raw = RawPokemonSpecies.fromJson(json);
  return PokemonSpecies(
    id: raw.id,
    name: raw.name,
    flavorTexts: raw.flavorTextEntries
        .map(
          (entry) => PokemonSpeciesFlavorText(
            text: TextNormalizer.cleanPokeApiText(entry.flavorText),
            language: entry.language.name,
            version: entry.version?.name ?? '',
          ),
        )
        .toList(),
    genera: {for (final g in raw.genera) g.language.name: g.genus},
    generation: raw.generation?.name,
    habitat: raw.habitat?.name,
    captureRate: raw.captureRate,
    baseHappiness: raw.baseHappiness,
    evolutionChainUrl: raw.evolutionChain?.url,
  );
}

EvolutionChain mapRawEvolutionChain(RawJson json) {
  final raw = RawEvolutionChain.fromJson(json);
  return EvolutionChain(id: raw.id, root: _toEvolutionNode(raw.chain));
}

EvolutionNode _toEvolutionNode(RawChainLink link) {
  final id = PokeApiUrlHelper.extractId(link.species.url);
  final triggers = link.evolutionDetails.map((d) {
    return EvolutionTriggerDetail(
      triggerType: EvolutionTriggerType.fromApiName(d.trigger?.name),
      minLevel: d.minLevel,
      item: d.item?.name,
      heldItem: d.heldItem?.name,
      minHappiness: d.minHappiness,
      timeOfDay: d.timeOfDay,
      location: d.location?.name,
      knownMove: d.knownMove?.name,
      knownMoveType: d.knownMoveType?.name,
      turnUpsideDown: d.turnUpsideDown,
      tradeSpecies: d.tradeSpecies?.name,
      relativePhysicalStats: d.relativePhysicalStats,
      needsRain: d.needsOverworldRain,
      gender: d.gender,
      partySpecies: d.partySpecies?.name,
      partyType: d.partyType?.name,
      minBeauty: d.minBeauty,
      minAffection: d.minAffection,
    );
  }).toList();

  return EvolutionNode(
    speciesId: id,
    speciesName: link.species.name,
    spriteUrl: PokeApiUrlHelper.officialArtworkUrl(id),
    triggers: triggers,
    evolvesTo: link.evolvesTo.map(_toEvolutionNode).toList(),
  );
}

AbilityDetail mapRawAbilityDetail(RawJson json) {
  final raw = RawAbilityDetail.fromJson(json);
  final flavorTexts = <String, String>{};
  for (final entry in raw.flavorTextEntries) {
    flavorTexts.putIfAbsent(
      entry.language.name,
      () => TextNormalizer.cleanPokeApiText(entry.flavorText),
    );
  }

  final effects = <String, String>{};
  final shortEffects = <String, String>{};
  for (final entry in raw.effectEntries) {
    effects[entry.language.name] = TextNormalizer.cleanPokeApiText(
      entry.effect,
    );
    shortEffects[entry.language.name] = TextNormalizer.cleanPokeApiText(
      entry.shortEffect,
    );
  }

  return AbilityDetail(
    id: raw.id,
    name: raw.name,
    flavorTexts: flavorTexts,
    effects: effects,
    shortEffects: shortEffects,
  );
}
