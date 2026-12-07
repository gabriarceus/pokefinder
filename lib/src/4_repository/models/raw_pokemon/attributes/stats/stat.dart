import 'package:json_annotation/json_annotation.dart';

part 'stat.g.dart';

@JsonSerializable(createToJson: false)
class Stat {
  const Stat({required this.name});

  final String name;

  factory Stat.fromJson(Map<String, dynamic> json) => _$StatFromJson(json);
}
