import 'package:json_annotation/json_annotation.dart';

part 'cries.g.dart';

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
