import 'package:json_annotation/json_annotation.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon/attributes/named_api_resource.dart';

part 'raw_game_index.g.dart';

@JsonSerializable(createToJson: false)
class RawGameIndex {
  const RawGameIndex({required this.version});

  final NamedAPIResource version;

  factory RawGameIndex.fromJson(Map<String, dynamic> json) =>
      _$RawGameIndexFromJson(json);
}
