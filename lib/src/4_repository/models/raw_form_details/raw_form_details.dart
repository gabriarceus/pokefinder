import 'package:json_annotation/json_annotation.dart';
import 'package:pokefinder/src/4_repository/models/raw_pokemon/raw_pokemon_attributes.dart';

part 'raw_form_details.g.dart';

/// Raw data for a single Pokémon form, parsed from the form endpoint.
@JsonSerializable(createToJson: false)
class RawFormDetails {
  const RawFormDetails({
    required this.id,
    required this.name,
    required this.types,
  });

  final int id;
  final String name;
  final List<TypeContainer> types;

  factory RawFormDetails.fromJson(Map<String, dynamic> json) =>
      _$RawFormDetailsFromJson(json);
}
