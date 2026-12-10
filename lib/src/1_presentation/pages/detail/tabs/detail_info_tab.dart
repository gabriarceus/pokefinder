import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/di/presentation_bloc_factory.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/detail_species_section.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/detail_tab_scroll_view.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/detail_widgets.dart';
import 'package:pokefinder/src/1_presentation/widgets/section_title.dart';
import 'package:pokefinder/src/1_presentation/widgets/surface_card.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Info tab of the detail page: size, Pokédex entry, species data, forms,
/// sprites, abilities and cries.
class DetailInfoTab extends StatelessWidget {
  const DetailInfoTab({
    super.key,
    required this.pokemon,
    required this.audioController,
    required this.onFormTap,
    this.selectedFormName,
  });

  final Pokemon pokemon;
  final CryAudioController audioController;
  final VoidCallback onFormTap;
  final String? selectedFormName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(pokemon.speciesUrl),
      create: (_) =>
          createLoadCubit((repo) => repo.getPokemonSpecies(pokemon.speciesUrl)),
      child: _DetailInfoTabContent(
        pokemon: pokemon,
        audioController: audioController,
        onFormTap: onFormTap,
        selectedFormName: selectedFormName,
      ),
    );
  }
}

class _DetailInfoTabContent extends StatelessWidget {
  const _DetailInfoTabContent({
    required this.pokemon,
    required this.audioController,
    required this.onFormTap,
    this.selectedFormName,
  });

  final Pokemon pokemon;
  final CryAudioController audioController;
  final VoidCallback onFormTap;
  final String? selectedFormName;

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    final unitSystem = context.select<PreferencesCubit, UnitSystem>(
      (cubit) => cubit.state.unitSystem,
    );
    final locale = Localizations.localeOf(context).languageCode;
    final displayName = context.translatePokemonName(
      name: pokemon.name,
      id: pokemon.id,
      speciesName: pokemon.speciesName,
    );

    return DetailTabScrollView(
      storageKey: 'detail_info',
      slivers: [
        SliverList.list(
          children: [
            const DetailGameVersionSelector(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _MeasureCard(
                    icon: Icons.scale_rounded,
                    value: MeasurementFormatter.formatWeight(
                      pokemon.weightInKg,
                      unitSystem,
                      locale: locale,
                    ),
                    label: t.weight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MeasureCard(
                    icon: Icons.straighten_rounded,
                    value: MeasurementFormatter.formatHeight(
                      pokemon.heightInMeters,
                      unitSystem,
                      locale: locale,
                    ),
                    label: t.height,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            DetailSpeciesSection(pokemon: pokemon),
            if (pokemon.forms.length > 1) ...[
              AlternateFormsWidget(
                pokemon: pokemon,
                selectedFormName: selectedFormName,
              ),
              const SizedBox(height: 24),
            ],
            SpriteGalleryWidget(pokemon: pokemon),
            const SizedBox(height: 24),
            SectionTitle(t.abilities),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final ability in pokemon.abilities)
                  _AbilityChip(ability: ability),
              ],
            ),
            const SizedBox(height: 24),
            SectionTitle(t.cries),
            Row(
              children: [
                Expanded(
                  child: CryPlayButton(
                    controller: audioController,
                    cryUrl: pokemon.cry,
                    label: t.cryLatest,
                    pokemonName: displayName,
                  ),
                ),
                if (pokemon.cryLegacy != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: CryPlayButton(
                      controller: audioController,
                      cryUrl: pokemon.cryLegacy!,
                      label: t.cryLegacy,
                      pokemonName: displayName,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.tonalIcon(
              onPressed: onFormTap,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: Text(
                t.formSelectorTitle,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MeasureCard extends StatelessWidget {
  const _MeasureCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      margin: EdgeInsets.zero,
      alpha: 0.5,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, size: 28, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AbilityChip extends StatelessWidget {
  const _AbilityChip({required this.ability});

  final PokemonAbility ability;

  @override
  Widget build(BuildContext context) {
    final name = context.translateAbility(ability.name);
    final label = ability.isHidden
        ? '$name (${context.t().abilityHidden})'
        : name;
    return ActionChip(
      avatar: Icon(
        ability.isHidden
            ? Icons.visibility_off_outlined
            : Icons.info_outline_rounded,
        size: 16,
      ),
      label: Text(label),
      side: ability.isHidden
          ? BorderSide(color: Theme.of(context).colorScheme.primary)
          : null,
      onPressed: () => AbilityDetailBottomSheet.show(
        context,
        abilityName: ability.name,
        displayName: name,
        isHidden: ability.isHidden,
      ),
    );
  }
}
