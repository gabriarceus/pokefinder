import 'package:equatable/equatable.dart';

/// Domain entity representing detailed information about a Pokémon ability.
class AbilityDetail extends Equatable {
  const AbilityDetail({
    required this.id,
    required this.name,
    this.flavorTexts = const {},
    this.effects = const {},
    this.shortEffects = const {},
  });

  final int id;
  final String name;
  final Map<String, String> flavorTexts;
  final Map<String, String> effects;
  final Map<String, String> shortEffects;

  /// Returns the short effect or flavor text for [languageCode], with English fallback.
  String descriptionFor(String? languageCode) {
    final lang = languageCode ?? 'en';
    final shortEffect = shortEffects[lang];
    if (shortEffect != null && shortEffect.isNotEmpty) {
      return shortEffect;
    }
    final flavorText = flavorTexts[lang];
    if (flavorText != null && flavorText.isNotEmpty) {
      return flavorText;
    }
    final englishShortEffect = shortEffects['en'];
    if (englishShortEffect != null && englishShortEffect.isNotEmpty) {
      return englishShortEffect;
    }
    final englishFlavorText = flavorTexts['en'];
    if (englishFlavorText != null && englishFlavorText.isNotEmpty) {
      return englishFlavorText;
    }
    return '';
  }

  /// Returns the detailed in-battle effect for [languageCode], with English fallback.
  String effectFor(String? languageCode) {
    final lang = languageCode ?? 'en';
    final effect = effects[lang];
    if (effect != null && effect.isNotEmpty) {
      return effect;
    }
    final englishEffect = effects['en'];
    if (englishEffect != null && englishEffect.isNotEmpty) {
      return englishEffect;
    }
    return descriptionFor(lang);
  }

  @override
  List<Object?> get props => [id, name, flavorTexts, effects, shortEffects];
}
