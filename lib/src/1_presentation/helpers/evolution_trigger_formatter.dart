import 'package:pokefinder/l10n/app_localizations.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/3_domain/entities/evolution_chain.dart';
import 'package:pokefinder/src/3_domain/helpers/string_casing_extensions.dart';

/// Formatter for converting [EvolutionTriggerDetail] into human-readable,
/// localized trigger badges.
class EvolutionTriggerFormatter {
  const EvolutionTriggerFormatter._();

  static String? _nonBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Formats [detail] as a localized label, listing extra requirements in
  /// parentheses.
  static String format(
    EvolutionTriggerDetail detail, {
    required AppLocalizations l10n,
  }) {
    if (detail.triggerType == EvolutionTriggerType.shed) {
      return l10n.evolutionTriggerShed;
    }

    final locale = l10n.localeName;
    final parts = <String>[];
    var heldItemConsumed = false;

    if (detail.triggerType == EvolutionTriggerType.trade) {
      if (_nonBlank(detail.tradeSpecies) case final species?) {
        parts.add(
          l10n.evolutionTriggerTradeSpecies(species: species.toDisplayCase()),
        );
      } else if (_nonBlank(detail.heldItem) case final heldItem?) {
        heldItemConsumed = true;
        parts.add(
          l10n.evolutionTriggerTradeItem(
            item: translateItemSlug(heldItem, locale),
          ),
        );
      } else {
        parts.add(l10n.evolutionTriggerTrade);
      }
    }

    if (detail.minLevel case final level?) {
      parts.add(l10n.evolutionTriggerLevel(level: level));
    }
    if (_nonBlank(detail.item) case final item?) {
      parts.add(
        l10n.evolutionTriggerItem(item: translateItemSlug(item, locale)),
      );
    }
    if (!heldItemConsumed) {
      if (_nonBlank(detail.heldItem) case final heldItem?) {
        parts.add(
          l10n.evolutionTriggerHeldItem(
            item: translateItemSlug(heldItem, locale),
          ),
        );
      }
    }
    if (detail.minHappiness != null) {
      parts.add(l10n.evolutionTriggerHappiness);
    }
    if (detail.minAffection != null) {
      parts.add(l10n.evolutionTriggerAffection);
    }
    if (detail.minBeauty != null) {
      parts.add(l10n.evolutionTriggerBeauty);
    }
    if (_nonBlank(detail.location) case final location?) {
      parts.add(
        l10n.evolutionTriggerLocation(
          location: translateLocationSlug(location, locale),
        ),
      );
    }
    if (_nonBlank(detail.knownMove) case final knownMove?) {
      parts.add(
        l10n.evolutionTriggerMove(move: translateMoveSlug(knownMove, locale)),
      );
    }
    if (_nonBlank(detail.knownMoveType) case final moveType?) {
      parts.add(
        l10n.evolutionTriggerMoveType(type: l10n.translateType(moveType)),
      );
    }
    if (detail.turnUpsideDown) {
      parts.add(l10n.evolutionTriggerTurnUpsideDown);
    }
    if (detail.needsRain) {
      parts.add(l10n.evolutionTriggerRain);
    }
    if (detail.relativePhysicalStats case final stats?) {
      if (stats > 0) {
        parts.add(l10n.evolutionTriggerAtkGtDef);
      } else if (stats < 0) {
        parts.add(l10n.evolutionTriggerDefGtAtk);
      } else {
        parts.add(l10n.evolutionTriggerAtkEqDef);
      }
    }
    if (_nonBlank(detail.partySpecies) case final species?) {
      parts.add(
        l10n.evolutionTriggerPartySpecies(species: species.toDisplayCase()),
      );
    }
    if (_nonBlank(detail.partyType) case final partyType?) {
      parts.add(
        l10n.evolutionTriggerPartyType(type: l10n.translateType(partyType)),
      );
    }
    if (detail.gender == 1) {
      parts.add(l10n.evolutionTriggerGenderFemale);
    } else if (detail.gender == 2) {
      parts.add(l10n.evolutionTriggerGenderMale);
    }
    final timeOfDay = _nonBlank(detail.timeOfDay)?.toLowerCase();
    if (timeOfDay == 'day') {
      parts.add(l10n.evolutionTriggerDay);
    } else if (timeOfDay == 'night') {
      parts.add(l10n.evolutionTriggerNight);
    }

    if (parts.isEmpty) return l10n.evolutionTriggerOther;
    if (parts.length == 1) return parts.first;
    return '${parts.first} (${parts.skip(1).join(', ')})';
  }
}
