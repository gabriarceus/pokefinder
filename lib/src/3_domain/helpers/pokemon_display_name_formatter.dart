import 'package:pokefinder/src/3_domain/entities/pokemon_form_category.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_regional_group.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_form_classifier.dart';
import 'package:pokefinder/src/3_domain/helpers/string_casing_extensions.dart';

/// Pure domain formatter for Pokédex numbers, localized Pokémon display names,
/// and form badge labels.
class PokemonDisplayNameFormatter {
  const PokemonDisplayNameFormatter._();

  static const _defaultCanonicalSuffixes = [
    '-normal',
    '-altered',
    '-land',
    '-standard',
    '-incarnate',
    '-ordinary',
    '-aria',
    '-male',
    '-shield',
    '-average',
    '-50',
    '-baile',
    '-midday',
    '-solo',
    '-red-meteor',
    '-disguised',
    '-amped',
    '-ice',
    '-full-belly',
    '-single-strike',
    '-plant',
    '-red-striped',
    '-two-segment',
    '-zero',
    '-family-of-four',
    '-curly',
    '-green-plumage',
  ];

  static const Map<String, String> _specialSpeciesNames = {
    'mr-mime': 'Mr. Mime',
    'mr-rime': 'Mr. Rime',
    'mime-jr': 'Mime Jr.',
    'ho-oh': 'Ho-Oh',
    'porygon-z': 'Porygon-Z',
    'type-null': 'Type: Null',
    'jangmo-o': 'Jangmo-o',
    'hakamo-o': 'Hakamo-o',
    'kommo-o': 'Kommo-o',
    'tapu-koko': 'Tapu Koko',
    'tapu-lele': 'Tapu Lele',
    'tapu-bulu': 'Tapu Bulu',
    'tapu-fini': 'Tapu Fini',
    'ting-lu': 'Ting-Lu',
    'chien-pao': 'Chien-Pao',
    'wo-chien': 'Wo-Chien',
    'chi-yu': 'Chi-Yu',
  };

  /// Formats a canonical Pokédex species number as a four-digit `#0001` label.
  static String formatDexNumber(int id) => '#${id.toString().padLeft(4, '0')}';

  /// Formats an official Pokémon display name in English or Italian.
  static String formatDisplayName({
    required String name,
    required String parentSpeciesName,
    required PokemonFormCategory category,
    PokemonRegionalGroup? regionalGroup,
    String languageCode = 'en',
  }) {
    final cleanParent = _cleanCanonicalDisplayName(parentSpeciesName);
    final isIt = languageCode.toLowerCase().startsWith('it');

    switch (category) {
      case PokemonFormCategory.canonical:
        return _cleanCanonicalDisplayName(name);

      case PokemonFormCategory.mega:
        final lower = name.toLowerCase();
        final base = lower.endsWith('-mega-x')
            ? 'Mega $cleanParent X'
            : lower.endsWith('-mega-y')
            ? 'Mega $cleanParent Y'
            : lower.endsWith('-mega-z')
            ? 'Mega $cleanParent Z'
            : 'Mega $cleanParent';
        final qualifier = _megaQualifier(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
        );
        return qualifier == null ? base : '$base ($qualifier)';

      case PokemonFormCategory.primal:
        return isIt ? 'Archeo $cleanParent' : 'Primal $cleanParent';

      case PokemonFormCategory.regional:
        final group =
            regionalGroup ?? PokemonFormClassifier.resolveRegionalGroup(name);
        final base = switch (group) {
          PokemonRegionalGroup.alola =>
            isIt ? '$cleanParent di Alola' : 'Alolan $cleanParent',
          PokemonRegionalGroup.galar =>
            isIt ? '$cleanParent di Galar' : 'Galarian $cleanParent',
          PokemonRegionalGroup.hisui =>
            isIt ? '$cleanParent di Hisui' : 'Hisuian $cleanParent',
          PokemonRegionalGroup.paldea =>
            isIt ? '$cleanParent di Paldea' : 'Paldean $cleanParent',
          null => '$cleanParent (${category.name.toDisplayCase()})',
        };
        final qualifier = _regionalQualifier(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
          group: group,
        );
        return qualifier == null ? base : '$base ($qualifier)';

      case PokemonFormCategory.gmax:
        final base = isIt ? '$cleanParent Gigamax' : 'Gigantamax $cleanParent';
        final qualifier = _gmaxQualifier(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
        );
        return qualifier == null ? base : '$base ($qualifier)';

      case PokemonFormCategory.battleMode:
        return _formatBattleModeName(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
          cleanParent: cleanParent,
          isItalian: isIt,
        );

      case PokemonFormCategory.cosmetic:
        return _formatSuffixName(
          name: name,
          rawParent: _rawParentSlug(name, parentSpeciesName),
          cleanParent: cleanParent,
        );
    }
  }

  /// Formats the pill badge label for an alternate form, or null for canonical
  /// entries.
  static String? formatFormBadge({
    required String name,
    required PokemonFormCategory category,
    PokemonRegionalGroup? regionalGroup,
    String? parentSpeciesName,
  }) {
    final lower = name.toLowerCase();
    return switch (category) {
      PokemonFormCategory.mega =>
        lower.endsWith('-mega-x')
            ? 'MEGA X'
            : lower.endsWith('-mega-y')
            ? 'MEGA Y'
            : lower.endsWith('-mega-z')
            ? 'MEGA Z'
            : 'MEGA',
      PokemonFormCategory.primal => 'PRIMAL',
      PokemonFormCategory.regional =>
        (regionalGroup ?? PokemonFormClassifier.resolveRegionalGroup(lower))
                ?.name
                .toUpperCase() ??
            'REGIONAL',
      PokemonFormCategory.gmax => 'G-MAX',
      PokemonFormCategory.battleMode => _resolveBattleBadge(
        name,
        parentSpeciesName ??
            PokemonFormClassifier.resolveParentSpeciesName(
              PokemonFormClassifier.resolveParentSpeciesId(name),
            ),
      ),
      PokemonFormCategory.cosmetic => 'SPECIAL',
      PokemonFormCategory.canonical => null,
    };
  }

  static String _cleanCanonicalDisplayName(String name) {
    var clean = name;
    for (final suffix in _defaultCanonicalSuffixes) {
      if (clean.endsWith(suffix)) {
        clean = clean.substring(0, clean.length - suffix.length);
        break;
      }
    }

    return _specialSpeciesNames[clean] ?? clean.toDisplayCase();
  }

  static String _formatBattleModeName({
    required String name,
    required String rawParent,
    required String cleanParent,
    required bool isItalian,
  }) {
    if (name.startsWith('rotom-')) {
      final suffix = name.substring('rotom-'.length);
      return switch (suffix) {
        'wash' => isItalian ? 'Rotom (Lavaggio)' : 'Rotom (Wash)',
        'heat' => isItalian ? 'Rotom (Calore)' : 'Rotom (Heat)',
        'frost' => isItalian ? 'Rotom (Gelo)' : 'Rotom (Frost)',
        'fan' => isItalian ? 'Rotom (Vortice)' : 'Rotom (Fan)',
        'mow' => isItalian ? 'Rotom (Taglio)' : 'Rotom (Mow)',
        _ => 'Rotom (${suffix.toDisplayCase()})',
      };
    }

    if (name.startsWith('deoxys-')) {
      final suffix = name.substring('deoxys-'.length);
      return switch (suffix) {
        'attack' => isItalian ? 'Deoxys (Attacco)' : 'Deoxys (Attack)',
        'defense' => isItalian ? 'Deoxys (Difesa)' : 'Deoxys (Defense)',
        'speed' => isItalian ? 'Deoxys (Velocità)' : 'Deoxys (Speed)',
        _ => 'Deoxys (${suffix.toDisplayCase()})',
      };
    }

    if (name == 'giratina-origin') {
      return isItalian ? 'Giratina (Originale)' : 'Giratina (Origin)';
    }

    if (name == 'shaymin-sky') {
      return isItalian ? 'Shaymin (Cielo)' : 'Shaymin (Sky)';
    }

    if (name == 'aegislash-blade') {
      return isItalian ? 'Aegislash (Spada)' : 'Aegislash (Blade)';
    }

    return _formatSuffixName(
      name: name,
      rawParent: rawParent,
      cleanParent: cleanParent,
    );
  }

  /// Formats [name] as "[cleanParent] (Suffix)", the suffix being what follows
  /// the raw parent slug.
  static String _formatSuffixName({
    required String name,
    required String rawParent,
    required String cleanParent,
  }) {
    final formPart = _formPartAfterParent(name, rawParent) ?? name;
    return '$cleanParent (${formPart.toDisplayCase()})';
  }

  /// Battle-mode badge from the form part after the canonical parent slug, so
  /// multi-word qualifiers keep every word (`RAPID STRIKE`, `POM POM`).
  static String _resolveBattleBadge(String name, String parentSpeciesName) {
    final rawParent = _rawParentSlug(name, parentSpeciesName);
    var remainder = _formPartAfterParent(name, rawParent);
    if (remainder == null) {
      final lastDash = name.lastIndexOf('-');
      remainder = (lastDash != -1 && lastDash < name.length - 1)
          ? name.substring(lastDash + 1)
          : name;
    }
    if (remainder.isEmpty) return 'FORM';
    return remainder.replaceAll('-', ' ').toUpperCase();
  }

  /// Species slug that prefixes [name], falling back to the reported parent.
  static String _rawParentSlug(String name, String parentSpeciesName) {
    final speciesPrefix = PokemonFormClassifier.resolveSpeciesSlugPrefix(name);
    return speciesPrefix.isNotEmpty
        ? speciesPrefix
        : parentSpeciesName.toLowerCase();
  }

  /// Returns the part of [name] after the raw parent slug, or null when the
  /// name does not start with that slug.
  static String? _formPartAfterParent(String name, String rawParent) {
    if (rawParent.isEmpty) return null;
    final lowerName = name.toLowerCase();
    if (!lowerName.startsWith('$rawParent-')) return null;
    return name.substring(rawParent.length + 1);
  }

  /// Sub-form qualifier before `-mega*` (e.g. `Original` for
  /// `magearna-original-mega`), or null for plain Mega forms.
  static String? _megaQualifier({
    required String name,
    required String rawParent,
  }) {
    final formPart = _formPartAfterParent(name, rawParent)?.toLowerCase();
    if (formPart == null) return null;
    const suffixes = ['-mega-x', '-mega-y', '-mega-z', '-mega'];
    for (final suffix in suffixes) {
      if (formPart.endsWith(suffix)) {
        final qualifier = formPart.substring(
          0,
          formPart.length - suffix.length,
        );
        return qualifier.isEmpty ? null : qualifier.toDisplayCase();
      }
    }
    return null;
  }

  /// Qualifier that follows the regional marker (e.g. `Combat Breed` for
  /// `tauros-paldea-combat-breed`), or null for single-variant forms.
  static String? _regionalQualifier({
    required String name,
    required String rawParent,
    required PokemonRegionalGroup? group,
  }) {
    if (group == null) return null;
    final formPart = _formPartAfterParent(name, rawParent)?.toLowerCase();
    if (formPart == null) return null;
    final marker = group.name;
    if (!formPart.startsWith('$marker-')) return null;
    final qualifier = formPart.substring(marker.length + 1);
    return qualifier.isEmpty ? null : qualifier.toDisplayCase();
  }

  /// Sub-form qualifier of a Gigantamax form (e.g. `Rapid Strike` for
  /// `urshifu-rapid-strike-gmax`), or null when the form has none.
  static String? _gmaxQualifier({
    required String name,
    required String rawParent,
  }) {
    final formPart = _formPartAfterParent(name, rawParent)?.toLowerCase();
    if (formPart == null || formPart == 'gmax') return null;
    final qualifier = formPart.endsWith('-gmax')
        ? formPart.substring(0, formPart.length - '-gmax'.length)
        : formPart;
    return qualifier.isEmpty ? null : qualifier.toDisplayCase();
  }
}
