import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/evolution_chain_widget.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/label_value_row.dart';
import 'package:pokefinder/src/1_presentation/widgets/failure_retry_card.dart';
import 'package:pokefinder/src/1_presentation/widgets/section_title.dart';
import 'package:pokefinder/src/1_presentation/widgets/surface_card.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Pokédex entry, species metadata, and evolution chain for a Pokémon.
class DetailSpeciesSection extends StatelessWidget {
  const DetailSpeciesSection({super.key, required this.pokemon});

  final Pokemon pokemon;

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    final locale = Localizations.localeOf(context).languageCode;
    final selectedVersion = context.select<DetailGameVersionCubit, String>(
      (cubit) => cubit.state.selectedVersion,
    );
    final speciesState = context.watch<LoadCubit<PokemonSpecies>>().state;

    final baseExp = pokemon.baseExperience;
    final aboutRows = <LabelValueRow>[
      LabelValueRow(
        label: t.baseExp,
        value: baseExp != null ? t.baseExpValue(value: baseExp) : '-',
      ),
      if (speciesState case LoadSuccess(value: final species)) ...[
        if (species.generation != null)
          LabelValueRow(
            label: t.generation,
            value: context.translateGeneration(species.generation!),
          ),
        if (species.habitat != null)
          LabelValueRow(
            label: t.habitat,
            value: context.translateHabitat(species.habitat!),
          ),
        if (species.captureRate != null)
          LabelValueRow(label: t.captureRate, value: '${species.captureRate}'),
        if (species.baseHappiness != null)
          LabelValueRow(
            label: t.baseHappiness,
            value: '${species.baseHappiness}',
          ),
      ],
      LabelValueRow(
        label: t.defaultForm,
        value: pokemon.isDefault ? t.yes : t.no,
      ),
    ];

    final aboutCard = SurfaceCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final (index, row) in aboutRows.indexed) ...[
              if (index > 0) const Divider(),
              row,
            ],
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (speciesState) {
          LoadInProgress() => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          LoadFailure(:final failure) => Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: FailureRetryCard(
              message: failure.localizedMessage(context),
              onRetry: () => context.read<LoadCubit<PokemonSpecies>>().load(),
            ),
          ),
          LoadSuccess(value: final species) => _FlavorTextSection(
            genus: species.genusFor(locale),
            flavorText: species.flavorTextFor(
              languageCode: locale,
              version: selectedVersion,
            ),
          ),
        },
        SectionTitle(t.about),
        aboutCard,
        const SizedBox(height: 24),
        if (speciesState case LoadSuccess(
          value: PokemonSpecies(:final evolutionChainUrl?),
        )) ...[
          EvolutionChainWidget(
            evolutionChainUrl: evolutionChainUrl,
            currentSpeciesName: pokemon.speciesName,
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}

class _FlavorTextSection extends StatelessWidget {
  const _FlavorTextSection({required this.genus, required this.flavorText});

  final String genus;
  final String flavorText;

  @override
  Widget build(BuildContext context) {
    if (genus.isEmpty && flavorText.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(context.t().flavorText),
          SurfaceCard(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (genus.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        genus,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (flavorText.isNotEmpty)
                    Text(
                      flavorText,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
