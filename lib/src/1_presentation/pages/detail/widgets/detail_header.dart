import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/1_presentation/widgets/sprite_box_image.dart';
import 'package:pokefinder/src/1_presentation/widgets/type_chip.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_type.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_display_name_formatter.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_form_classifier.dart';

/// Minimum height of the name and number row.
const _kMinNameRowHeight = 44.0;

/// Minimum height reserved for the chips and sprite row before shrinking the
/// name row on compact viewports.
const _kReservedBottomHeight = 56.0;

/// Name, canonical Pokédex number, type chips and sprite of the displayed
/// Pokémon form.
///
/// The sprite fills the height left below the name row, up to 160 dp.
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.selectedFormName,
    required this.pokemonId,
    required this.speciesName,
    required this.textColor,
    required this.spriteDefault,
    required this.spriteShiny,
    this.type1,
    this.type2,
    this.showShiny = false,
  });

  final String selectedFormName;
  final int pokemonId;
  final String speciesName;
  final Color textColor;
  final String spriteDefault;
  final String spriteShiny;
  final PokemonType? type1;
  final PokemonType? type2;
  final bool showShiny;

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    final displayFormName = context.translatePokemonName(
      name: selectedFormName,
      id: pokemonId,
      speciesName: speciesName,
    );
    final shinyLabel = showShiny ? t.formSelectorShiny : t.defaultForm;
    final parentSpeciesId = PokemonFormClassifier.resolveParentSpeciesId(
      selectedFormName,
      id: pokemonId,
    );
    final number = PokemonDisplayNameFormatter.formatDexNumber(parentSpeciesId);
    final types = [type1, type2].whereType<PokemonType>().toList();
    final nameStyle = Theme.of(context).textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w900,
      color: textColor,
    );

    // Tapping either chip presets the calculator with this Pokémon's full
    // 1–2 defending types, so the defensive profile stays intact.
    Widget tappableChip(
      PokemonType type,
      double minTapHeight,
      double maxTapHeight,
    ) {
      final typeName = context.translateType(type.apiName);
      void openMatchups() => context.push(AppRoutes.matchups(types));
      return Semantics(
        button: true,
        label: '$typeName, ${t.matchupViewMatchups}',
        excludeSemantics: true,
        onTap: openMatchups,
        child: Tooltip(
          message: t.matchupViewMatchups,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: openMatchups,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: minTapHeight,
                maxHeight: maxTapHeight,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: TypeChip(type: type),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final maxNameHeight = outerConstraints.hasBoundedHeight
            ? math.max(0.0, outerConstraints.maxHeight - _kReservedBottomHeight)
            : double.infinity;
        final maxNumberWidth = outerConstraints.hasBoundedWidth
            ? outerConstraints.maxWidth * 0.4
            : double.infinity;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Grows with the text scale on spacious screens and scales down
            // smoothly on narrow or short viewports so neither name nor chips
            // overflow or collapse.
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.min(_kMinNameRowHeight, maxNameHeight),
                maxHeight: maxNameHeight,
              ),
              child: Semantics(
                header: true,
                excludeSemantics: true,
                label: '$displayFormName, $number',
                child: Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(displayFormName, style: nameStyle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxNumberWidth),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(number, style: nameStyle),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // The sprite takes the height left after the name row, up to 160 dp.
            // No lower bound: the header can be handed less room than the sprite
            // would like (a short landscape screen, a large text scale, or
            // mid-collapse). The sprite shrinks instead; while the app bar is
            // collapsed the sprite is behind the toolbar anyway.
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final spriteSize = constraints.maxHeight.clamp(0.0, 160.0);
                  final minChipHeight = math.min(48.0, constraints.maxHeight);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // One line, scrollable if it does not fit: a `Wrap` grew
                      // to two lines at a 2.0 text scale and pushed the header
                      // past the height the collapsing app bar gives it.
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            spacing: 8,
                            children: [
                              for (final type in types)
                                tappableChip(
                                  type,
                                  minChipHeight,
                                  constraints.maxHeight,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        image: true,
                        excludeSemantics: true,
                        label: '$displayFormName, $shinyLabel',
                        // `AnimatedSwitcher`, not `AnimatedCrossFade`: the
                        // latter mounts both children, downloading the shiny
                        // artwork on every detail open even before the user
                        // toggles it.
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: SpriteBoxImage(
                            key: ValueKey(showShiny),
                            sprite: showShiny ? spriteShiny : spriteDefault,
                            size: spriteSize,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
