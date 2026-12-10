// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'raw_pokemon_attributes.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NamedAPIResource _$NamedAPIResourceFromJson(Map<String, dynamic> json) =>
    NamedAPIResource(name: json['name'] as String, url: json['url'] as String);

RawFlavorTextEntry _$RawFlavorTextEntryFromJson(Map<String, dynamic> json) =>
    RawFlavorTextEntry(
      flavorText: json['flavor_text'] as String,
      language: NamedAPIResource.fromJson(
        json['language'] as Map<String, dynamic>,
      ),
    );

Ability _$AbilityFromJson(Map<String, dynamic> json) =>
    Ability(name: json['name'] as String);

AbilityContainer _$AbilityContainerFromJson(Map<String, dynamic> json) =>
    AbilityContainer(
      ability: Ability.fromJson(json['ability'] as Map<String, dynamic>),
      isHidden: json['is_hidden'] as bool,
    );

Cries _$CriesFromJson(Map<String, dynamic> json) =>
    Cries(latest: json['latest'] as String?, legacy: json['legacy'] as String?);

RawGameIndex _$RawGameIndexFromJson(Map<String, dynamic> json) => RawGameIndex(
  version: NamedAPIResource.fromJson(json['version'] as Map<String, dynamic>),
);

RawHeldItem _$RawHeldItemFromJson(Map<String, dynamic> json) => RawHeldItem(
  item: NamedAPIResource.fromJson(json['item'] as Map<String, dynamic>),
  versionDetails: (json['version_details'] as List<dynamic>)
      .map((e) => RawHeldItemVersionDetail.fromJson(e as Map<String, dynamic>))
      .toList(),
);

RawHeldItemVersionDetail _$RawHeldItemVersionDetailFromJson(
  Map<String, dynamic> json,
) => RawHeldItemVersionDetail(
  rarity: (json['rarity'] as num).toInt(),
  version: NamedAPIResource.fromJson(json['version'] as Map<String, dynamic>),
);

RawMoveContainer _$RawMoveContainerFromJson(Map<String, dynamic> json) =>
    RawMoveContainer(
      move: NamedAPIResource.fromJson(json['move'] as Map<String, dynamic>),
      versionGroupDetails: (json['version_group_details'] as List<dynamic>)
          .map(
            (e) =>
                RawMoveVersionGroupDetail.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );

RawMoveVersionGroupDetail _$RawMoveVersionGroupDetailFromJson(
  Map<String, dynamic> json,
) => RawMoveVersionGroupDetail(
  levelLearnedAt: (json['level_learned_at'] as num).toInt(),
  moveLearnMethod: NamedAPIResource.fromJson(
    json['move_learn_method'] as Map<String, dynamic>,
  ),
  versionGroup: NamedAPIResource.fromJson(
    json['version_group'] as Map<String, dynamic>,
  ),
);

Stat _$StatFromJson(Map<String, dynamic> json) =>
    Stat(name: json['name'] as String);

StatContainer _$StatContainerFromJson(Map<String, dynamic> json) =>
    StatContainer(
      baseStat: (json['base_stat'] as num).toInt(),
      stat: Stat.fromJson(json['stat'] as Map<String, dynamic>),
    );

Type _$TypeFromJson(Map<String, dynamic> json) =>
    Type(url: json['url'] as String);

TypeContainer _$TypeContainerFromJson(Map<String, dynamic> json) =>
    TypeContainer(type: Type.fromJson(json['type'] as Map<String, dynamic>));
