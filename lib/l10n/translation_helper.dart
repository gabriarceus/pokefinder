import 'package:flutter/widgets.dart';
import 'package:pokefinder/l10n/abilities_db.dart';
import 'package:pokefinder/l10n/app_localizations.dart';
import 'package:pokefinder/l10n/items_db.dart';
import 'package:pokefinder/l10n/locations_db.dart';
import 'package:pokefinder/l10n/moves_db.dart';
import 'package:pokefinder/src/3_domain/entities/damage_class.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_display_name_formatter.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_form_classifier.dart';
import 'package:pokefinder/src/3_domain/helpers/string_casing_extensions.dart';

/// Matches blank or punctuation/dash-only placeholders (e.g. `-`, `—`).
final _placeholderOnlyRegex = RegExp(r'^[\p{Pd}\p{Po}\s]+$', unicode: true);

/// Returns [translation] unless it is blank or placeholder-only.
String? _usableTranslationOrNull(String? translation) {
  if (translation == null) return null;
  final trimmed = translation.trim();
  if (trimmed.isEmpty) return null;
  if (_placeholderOnlyRegex.hasMatch(trimmed)) return null;
  return translation;
}

/// Localized Pokémon type lookup shared by UI translators.
extension AppLocalizationsTypeX on AppLocalizations {
  /// Returns the localized name of [typeName], falling back to display case
  /// when unrecognized.
  String translateType(String typeName) {
    final key = typeName.toLowerCase().trim();
    return switch (key) {
      'normal' => typeNormal,
      'fire' => typeFire,
      'water' => typeWater,
      'grass' => typeGrass,
      'electric' => typeElectric,
      'ice' => typeIce,
      'fighting' => typeFighting,
      'poison' => typePoison,
      'ground' => typeGround,
      'flying' => typeFlying,
      'psychic' => typePsychic,
      'bug' => typeBug,
      'rock' => typeRock,
      'ghost' => typeGhost,
      'dragon' => typeDragon,
      'steel' => typeSteel,
      'fairy' => typeFairy,
      'dark' => typeDark,
      'stellar' => typeStellar,
      'shadow' => typeShadow,
      'unknown' => typeUnknown,
      _ => key.toDisplayCase(),
    };
  }
}

/// Bundled translations per language code, for each kind of PokeAPI slug.
const Map<String, Map<String, String>> _abilitiesByLocale = {'it': abilitiesDb};
const Map<String, Map<String, String>> _movesByLocale = {'it': movesDb};
const Map<String, Map<String, String>> _itemsByLocale = {'it': itemsDb};
const Map<String, Map<String, String>> _locationsByLocale = {'it': locationsDb};

/// Italian word for "route" in location names.
const Map<String, String> _routeWordByLocale = {'it': 'Percorso'};

/// Suffixes PokeAPI appends to a location slug that the database keys without.
const _kIgnoredSuffixes = ['-area'];

/// Location slugs whose PokeAPI name differs from the one in the database.
const Map<String, String> _slugAliases = {'mt-coronet': 'mount-coronet'};

/// Returns the [languageCode] translation of [slug] from [dbByLocale], or the
/// title-cased slug when there is none.
String _translate(
  Map<String, Map<String, String>> dbByLocale,
  String slug,
  String languageCode,
) {
  final key = slug.toLowerCase().trim();
  return _usableTranslationOrNull(dbByLocale[languageCode]?[key]) ??
      key.toDisplayCase();
}

/// Returns the display name of the move [slug] in [languageCode].
String translateMoveSlug(String slug, String languageCode) =>
    _translate(_movesByLocale, slug, languageCode);

/// Returns the display name of the item [slug] in [languageCode].
String translateItemSlug(String slug, String languageCode) =>
    _translate(_itemsByLocale, slug, languageCode);

final _routePattern = RegExp(r'^([a-z\-]+)-route-(\d+)(-area)?$');
final _floorPattern = RegExp(r'^(.+)-(b?\d+f)$');

/// Returns the display name of the location [slug] in [languageCode].
///
/// Every part of the slug is translated or the whole title-cased English name
/// is returned: a half-translated name is worse than an untranslated one.
String translateLocationSlug(String slug, String languageCode) {
  final rawKey = slug.toLowerCase().trim();
  final english = rawKey.toDisplayCase();
  final db = _locationsByLocale[languageCode];
  if (db == null) return english;

  final exact = _usableTranslationOrNull(db[_resolveAlias(rawKey)]);
  if (exact != null) {
    return exact;
  }

  final key = _stripIgnoredSuffixes(rawKey);
  final route = _routePattern.firstMatch(key);
  if (route != null) {
    final region = _usableTranslationOrNull(db[_resolveAlias(route.group(1)!)]);
    final routeWord = _routeWordByLocale[languageCode];
    if (region == null || routeWord == null) return english;
    return '$routeWord ${route.group(2)} ($region)';
  }

  final floor = _floorPattern.firstMatch(key);
  final base = floor != null && !db.containsKey(key) ? floor.group(1)! : key;
  final translated = _usableTranslationOrNull(db[_resolveAlias(base)]);
  if (translated == null) return english;
  return base == key
      ? translated
      : '$translated ${floor!.group(2)!.toUpperCase()}';
}

String _stripIgnoredSuffixes(String key) {
  var result = key;
  for (final suffix in _kIgnoredSuffixes) {
    if (result.endsWith(suffix) && result.length > suffix.length) {
      result = result.substring(0, result.length - suffix.length);
    }
  }
  return result;
}

String _resolveAlias(String key) => _slugAliases[key] ?? key;

/// Localized names of game versions and version groups, keyed by slug.
final Map<String, String Function(AppLocalizations)> _gameNames = {
  'red': (t) => t.gameRed,
  'blue': (t) => t.gameBlue,
  'yellow': (t) => t.gameYellow,
  'gold': (t) => t.gameGold,
  'silver': (t) => t.gameSilver,
  'crystal': (t) => t.gameCrystal,
  'ruby': (t) => t.gameRuby,
  'sapphire': (t) => t.gameSapphire,
  'emerald': (t) => t.gameEmerald,
  'firered': (t) => t.gameFirered,
  'leafgreen': (t) => t.gameLeafgreen,
  'diamond': (t) => t.gameDiamond,
  'pearl': (t) => t.gamePearl,
  'platinum': (t) => t.gamePlatinum,
  'heartgold': (t) => t.gameHeartgold,
  'soulsilver': (t) => t.gameSoulsilver,
  'black': (t) => t.gameBlack,
  'white': (t) => t.gameWhite,
  'black-2': (t) => t.gameBlack2,
  'white-2': (t) => t.gameWhite2,
  'x': (t) => t.gameX,
  'y': (t) => t.gameY,
  'omega-ruby': (t) => t.gameOmegaRuby,
  'alpha-sapphire': (t) => t.gameAlphaSapphire,
  'sun': (t) => t.gameSun,
  'moon': (t) => t.gameMoon,
  'ultra-sun': (t) => t.gameUltraSun,
  'ultra-moon': (t) => t.gameUltraMoon,
  'lets-go-pikachu': (t) => t.gameLetsGoPikachu,
  'lets-go-eevee': (t) => t.gameLetsGoEevee,
  'sword': (t) => t.gameSword,
  'shield': (t) => t.gameShield,
  'the-isle-of-armor-sword': (t) => t.gameTheIsleOfArmorSword,
  'the-isle-of-armor-shield': (t) => t.gameTheIsleOfArmorShield,
  'the-crown-tundra-sword': (t) => t.gameTheCrownTundraSword,
  'the-crown-tundra-shield': (t) => t.gameTheCrownTundraShield,
  'brilliant-diamond': (t) => t.gameBrilliantDiamond,
  'shining-pearl': (t) => t.gameShiningPearl,
  'legends-arceus': (t) => t.gameLegendsArceus,
  'scarlet': (t) => t.gameScarlet,
  'violet': (t) => t.gameViolet,
  'the-teal-mask-scarlet': (t) => t.gameTheTealMaskScarlet,
  'the-teal-mask-violet': (t) => t.gameTheTealMaskViolet,
  'the-indigo-disk-scarlet': (t) => t.gameTheIndigoDiskScarlet,
  'the-indigo-disk-violet': (t) => t.gameTheIndigoDiskViolet,
  'legends-za': (t) => t.gameLegendsZa,
  'mega-dimension': (t) => t.gameMegaDimension,
  'champions': (t) => t.gameChampions,
  'colosseum': (t) => t.gameColosseum,
  'xd': (t) => t.gameXd,
  'red-japan': (t) => t.gameRedJapan,
  'green-japan': (t) => t.gameGreenJapan,
  'blue-japan': (t) => t.gameBlueJapan,
  'red-green-japan': (t) => t.gameGroupRedGreenJapan,
  'red-blue': (t) => t.gameGroupRedBlue,
  'gold-silver': (t) => t.gameGroupGoldSilver,
  'ruby-sapphire': (t) => t.gameGroupRubySapphire,
  'firered-leafgreen': (t) => t.gameGroupFireredLeafgreen,
  'diamond-pearl': (t) => t.gameGroupDiamondPearl,
  'heartgold-soulsilver': (t) => t.gameGroupHeartgoldSoulsilver,
  'black-white': (t) => t.gameGroupBlackWhite,
  'black-2-white-2': (t) => t.gameGroupBlack2White2,
  'x-y': (t) => t.gameGroupXY,
  'omega-ruby-alpha-sapphire': (t) => t.gameGroupOmegaRubyAlphaSapphire,
  'sun-moon': (t) => t.gameGroupSunMoon,
  'ultra-sun-ultra-moon': (t) => t.gameGroupUltraSunUltraMoon,
  'lets-go-pikachu-lets-go-eevee': (t) => t.gameGroupLetsGoPikachuLetsGoEevee,
  'sword-shield': (t) => t.gameGroupSwordShield,
  'the-isle-of-armor': (t) => t.gameTheIsleOfArmor,
  'the-crown-tundra': (t) => t.gameTheCrownTundra,
  'brilliant-diamond-shining-pearl': (t) =>
      t.gameGroupBrilliantDiamondShiningPearl,
  'scarlet-violet': (t) => t.gameGroupScarletViolet,
  'the-teal-mask': (t) => t.gameTheTealMask,
  'the-indigo-disk': (t) => t.gameTheIndigoDisk,
};

/// Localized names of species habitats, keyed by slug.
final Map<String, String Function(AppLocalizations)> _habitatNames = {
  'cave': (t) => t.habitatCave,
  'forest': (t) => t.habitatForest,
  'grassland': (t) => t.habitatGrassland,
  'mountain': (t) => t.habitatMountain,
  'rare': (t) => t.habitatRare,
  'rough-terrain': (t) => t.habitatRoughTerrain,
  'sea': (t) => t.habitatSea,
  'urban': (t) => t.habitatUrban,
  'waters-edge': (t) => t.habitatWatersEdge,
};

/// Generation numbers keyed by the roman numeral of a `generation-<n>` slug.
const Map<String, int> _generationNumbers = {
  'i': 1,
  'ii': 2,
  'iii': 3,
  'iv': 4,
  'v': 5,
  'vi': 6,
  'vii': 7,
  'viii': 8,
  'ix': 9,
};

extension TranslationExtension on BuildContext {
  String get _languageCode => Localizations.localeOf(this).languageCode;

  /// Returns the localized display name for [entry].
  String translatePokemonIndexEntry(PokemonIndexEntry entry) {
    return entry.getDisplayName(languageCode: _languageCode);
  }

  /// Returns the display name of the Pokémon [name] with [id] of [speciesName].
  String translatePokemonName({
    required String name,
    required int id,
    required String speciesName,
  }) {
    return PokemonDisplayNameFormatter.formatDisplayName(
      name: name,
      parentSpeciesName: speciesName,
      category: PokemonFormClassifier.classifyCategory(name, id: id),
      regionalGroup: PokemonFormClassifier.resolveRegionalGroup(name),
      languageCode: _languageCode,
    );
  }

  String translateAbility(String name) =>
      _translate(_abilitiesByLocale, name, _languageCode);

  String translateMove(String name) => translateMoveSlug(name, _languageCode);

  /// Returns the localized display name for a held/evolution [item] slug.
  ///
  /// Falls back to title case, never to a raw UPPER-CASED slug.
  String translateItem(String name) => translateItemSlug(name, _languageCode);

  String translateLocation(String rawName) =>
      translateLocationSlug(rawName, _languageCode);

  String translateGameVersion(String gameName) {
    final key = gameName.toLowerCase().trim();
    final name = _gameNames[key];
    return name != null ? name(AppLocalizations.of(this)) : key.toDisplayCase();
  }

  /// Returns the localized label of a `generation-<roman>` slug (`Gen 1`),
  /// falling back to display case for an unknown slug.
  String translateGeneration(String slug) {
    final key = slug.toLowerCase().trim();
    final number = _generationNumbers[key.replaceFirst('generation-', '')];
    if (number == null) return key.toDisplayCase();
    return AppLocalizations.of(this).generationNum(number: number);
  }

  /// Returns the localized name of a species habitat slug, falling back to
  /// display case for an unknown slug.
  String translateHabitat(String slug) {
    final key = slug.toLowerCase().trim();
    return _habitatNames[key]?.call(AppLocalizations.of(this)) ??
        key.toDisplayCase();
  }

  /// Returns the localized name of the Pokémon [typeName], falling back to
  /// display case when the type is not recognized.
  String translateType(String typeName) {
    return AppLocalizations.of(this).translateType(typeName);
  }

  String translateDamageClass(DamageClass? damageClass) {
    if (damageClass == null) return '-';
    final t = AppLocalizations.of(this);
    return switch (damageClass) {
      DamageClass.physical => t.damageClassPhysical,
      DamageClass.special => t.damageClassSpecial,
      DamageClass.status => t.damageClassStatus,
    };
  }
}
