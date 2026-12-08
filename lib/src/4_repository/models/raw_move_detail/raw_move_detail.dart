import 'package:json_annotation/json_annotation.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon/raw_pokemon_attributes.dart';

part 'raw_move_detail.g.dart';

@JsonSerializable(createToJson: false)
class RawMoveDetail {
  const RawMoveDetail({
    required this.id,
    required this.name,
    this.accuracy,
    this.power,
    this.pp,
    required this.type,
    required this.damageClass,
    this.flavorTextEntries = const [],
  });

  final int id;
  final String name;
  final int? accuracy;
  final int? power;
  final int? pp;
  final NamedAPIResource type;
  @JsonKey(name: 'damage_class')
  final NamedAPIResource damageClass;
  @JsonKey(name: 'flavor_text_entries')
  final List<RawFlavorTextEntry> flavorTextEntries;

  factory RawMoveDetail.fromJson(Map<String, dynamic> json) =>
      _$RawMoveDetailFromJson(json);
}
