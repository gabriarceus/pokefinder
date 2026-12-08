import 'package:json_annotation/json_annotation.dart';

part 'raw_pokemon_attributes.g.dart';

@JsonSerializable(createToJson: false)
class NamedAPIResource {
  const NamedAPIResource({required this.name, required this.url});

  final String name;
  final String url;

  factory NamedAPIResource.fromJson(Map<String, dynamic> json) =>
      _$NamedAPIResourceFromJson(json);
}

@JsonSerializable(createToJson: false)
class RawFlavorTextEntry {
  const RawFlavorTextEntry({required this.flavorText, required this.language});

  @JsonKey(name: 'flavor_text')
  final String flavorText;
  final NamedAPIResource language;

  factory RawFlavorTextEntry.fromJson(Map<String, dynamic> json) =>
      _$RawFlavorTextEntryFromJson(json);
}

@JsonSerializable(createToJson: false)
class Ability {
  const Ability({required this.name});

  final String name;

  factory Ability.fromJson(Map<String, dynamic> json) =>
      _$AbilityFromJson(json);
}

@JsonSerializable(createToJson: false)
class AbilityContainer {
  const AbilityContainer({required this.ability, required this.isHidden});

  final Ability ability;

  @JsonKey(name: 'is_hidden')
  final bool isHidden;

  factory AbilityContainer.fromJson(Map<String, dynamic> json) =>
      _$AbilityContainerFromJson(json);
}

@JsonSerializable(createToJson: false)
class Cries {
  const Cries({this.latest, this.legacy});

  /// PokeAPI v2 sends `null` for forms and entries without an `.ogg` file.
  @JsonKey(name: 'latest')
  final String? latest;

  @JsonKey(name: 'legacy')
  final String? legacy;

  factory Cries.fromJson(Map<String, dynamic> json) => _$CriesFromJson(json);
}

@JsonSerializable(createToJson: false)
class RawGameIndex {
  const RawGameIndex({required this.version});

  final NamedAPIResource version;

  factory RawGameIndex.fromJson(Map<String, dynamic> json) =>
      _$RawGameIndexFromJson(json);
}

@JsonSerializable(createToJson: false)
class RawHeldItem {
  const RawHeldItem({required this.item, required this.versionDetails});

  final NamedAPIResource item;

  @JsonKey(name: 'version_details')
  final List<RawHeldItemVersionDetail> versionDetails;

  factory RawHeldItem.fromJson(Map<String, dynamic> json) =>
      _$RawHeldItemFromJson(json);
}

@JsonSerializable(createToJson: false)
class RawHeldItemVersionDetail {
  const RawHeldItemVersionDetail({required this.rarity, required this.version});

  final int rarity;
  final NamedAPIResource version;

  factory RawHeldItemVersionDetail.fromJson(Map<String, dynamic> json) =>
      _$RawHeldItemVersionDetailFromJson(json);
}

@JsonSerializable(createToJson: false)
class RawMoveContainer {
  const RawMoveContainer({
    required this.move,
    required this.versionGroupDetails,
  });

  final NamedAPIResource move;

  @JsonKey(name: 'version_group_details')
  final List<RawMoveVersionGroupDetail> versionGroupDetails;

  factory RawMoveContainer.fromJson(Map<String, dynamic> json) =>
      _$RawMoveContainerFromJson(json);
}

@JsonSerializable(createToJson: false)
class RawMoveVersionGroupDetail {
  const RawMoveVersionGroupDetail({
    required this.levelLearnedAt,
    required this.moveLearnMethod,
    required this.versionGroup,
  });

  @JsonKey(name: 'level_learned_at')
  final int levelLearnedAt;

  @JsonKey(name: 'move_learn_method')
  final NamedAPIResource moveLearnMethod;

  @JsonKey(name: 'version_group')
  final NamedAPIResource versionGroup;

  factory RawMoveVersionGroupDetail.fromJson(Map<String, dynamic> json) =>
      _$RawMoveVersionGroupDetailFromJson(json);
}

@JsonSerializable(createToJson: false)
class Stat {
  const Stat({required this.name});

  final String name;

  factory Stat.fromJson(Map<String, dynamic> json) => _$StatFromJson(json);
}

@JsonSerializable(createToJson: false)
class StatContainer {
  const StatContainer({required this.baseStat, required this.stat});

  @JsonKey(name: 'base_stat')
  final int baseStat;
  final Stat stat;

  factory StatContainer.fromJson(Map<String, dynamic> json) =>
      _$StatContainerFromJson(json);
}

@JsonSerializable(createToJson: false)
class Type {
  const Type({required this.url});

  final String url;

  factory Type.fromJson(Map<String, dynamic> json) => _$TypeFromJson(json);
}

@JsonSerializable(createToJson: false)
class TypeContainer {
  const TypeContainer({required this.type});

  final Type type;

  factory TypeContainer.fromJson(Map<String, dynamic> json) =>
      _$TypeContainerFromJson(json);
}
