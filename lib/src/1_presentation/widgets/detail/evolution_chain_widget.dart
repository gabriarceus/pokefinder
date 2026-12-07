import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:pokefinder/src/1_presentation/di/presentation_bloc_factory.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/helpers/evolution_trigger_formatter.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/surface_card.dart';
import 'package:pokefinder/src/1_presentation/widgets/failure_retry_card.dart';
import 'package:pokefinder/src/1_presentation/widgets/section_title.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_cubit.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_state.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Widget rendering an interactive, branching evolution tree for the current Pokémon.
class EvolutionChainWidget extends StatelessWidget {
  const EvolutionChainWidget({
    super.key,
    required this.evolutionChainUrl,
    required this.currentSpeciesName,
    required this.typeColor,
    required this.textColor,
  });

  final String? evolutionChainUrl;
  final String currentSpeciesName;
  final Color typeColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    if (evolutionChainUrl == null || evolutionChainUrl!.isEmpty) {
      return const SizedBox.shrink();
    }

    return BlocProvider(
      key: ValueKey(evolutionChainUrl),
      create: (context) => createEvolutionCubit(evolutionChainUrl!),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(context.t().evolutionChain),
          BlocBuilder<LoadCubit<EvolutionChain>, LoadState<EvolutionChain>>(
            builder: (context, state) => switch (state) {
              LoadInProgress() => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: CircularProgressIndicator(),
                ),
              ),
              LoadFailure(:final failure) => FailureRetryCard(
                message: failure.localizedMessage(context),
                onRetry: () => context.read<LoadCubit<EvolutionChain>>().load(),
              ),
              LoadSuccess(:final value) when value.root.isFinalStage => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Text(
                  context.t().noEvolutions,
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: textColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
              LoadSuccess(:final value) => _EvolutionTreeView(
                rootNode: value.root,
                currentSpeciesName: currentSpeciesName,
                typeColor: typeColor,
                textColor: textColor,
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _EvolutionTreeView extends StatelessWidget {
  const _EvolutionTreeView({
    required this.rootNode,
    required this.currentSpeciesName,
    required this.typeColor,
    required this.textColor,
  });

  final EvolutionNode rootNode;
  final String currentSpeciesName;
  final Color typeColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    // If the root evolves to multiple branches directly (e.g. Eevee, Tyrogue,
    // Applin), list each branch vertically. Every branch is recursive, so a
    // Stage 3 descendant (Wurmple -> Silcoon -> Beautifly) still renders.
    if (rootNode.evolvesTo.length > 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PokemonNodeCard(
            node: rootNode,
            isCurrent:
                rootNode.speciesName.toLowerCase() ==
                currentSpeciesName.toLowerCase(),
            typeColor: typeColor,
            textColor: textColor,
          ),
          const SizedBox(height: 12),
          for (final branch in rootNode.evolvesTo)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _TriggerArrow(
                          trigger: branch.triggers.firstOrNull,
                          typeColor: typeColor,
                        ),
                        _buildChainRow(context, branch),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    // Linear chain or branched stage 2 (e.g. Gloom -> Vileplume/Bellossom)
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: _buildChainRow(context, rootNode),
      ),
    );
  }

  Widget _buildChainRow(BuildContext context, EvolutionNode node) {
    if (node.isFinalStage) {
      return _PokemonNodeCard(
        node: node,
        isCurrent:
            node.speciesName.toLowerCase() == currentSpeciesName.toLowerCase(),
        typeColor: typeColor,
        textColor: textColor,
      );
    }

    if (node.evolvesTo.length == 1) {
      final nextNode = node.evolvesTo.first;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _PokemonNodeCard(
            node: node,
            isCurrent:
                node.speciesName.toLowerCase() ==
                currentSpeciesName.toLowerCase(),
            typeColor: typeColor,
            textColor: textColor,
          ),
          _TriggerArrow(
            trigger: nextNode.triggers.firstOrNull,
            typeColor: typeColor,
          ),
          _buildChainRow(context, nextNode),
        ],
      );
    }

    // Stage with multiple branches (e.g. Gloom -> Vileplume / Bellossom)
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _PokemonNodeCard(
          node: node,
          isCurrent:
              node.speciesName.toLowerCase() ==
              currentSpeciesName.toLowerCase(),
          typeColor: typeColor,
          textColor: textColor,
        ),
        const SizedBox(width: 8),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: node.evolvesTo.map((branch) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TriggerArrow(
                    trigger: branch.triggers.firstOrNull,
                    typeColor: typeColor,
                  ),
                  _buildChainRow(context, branch),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _PokemonNodeCard extends StatelessWidget {
  const _PokemonNodeCard({
    required this.node,
    required this.isCurrent,
    required this.typeColor,
    required this.textColor,
  });

  final EvolutionNode node;
  final bool isCurrent;
  final Color typeColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final displayName = context.translatePokemonName(
      name: node.speciesName,
      id: node.speciesId,
      speciesName: node.speciesName,
    );
    // Route to the default `/pokemon/` slug: species whose PokeAPI resource
    // requires a form suffix (`aegislash-shield`) would 404 when requested by
    // their plain species name.
    final defaultSlug = PokemonFormClassifier.resolveParentSpeciesName(
      node.speciesId,
      fallback: node.speciesName,
    );
    void openDetail() => context.push(AppRoutes.pokemon(defaultSlug));

    return Semantics(
      button: !isCurrent,
      selected: isCurrent,
      excludeSemantics: true,
      label: isCurrent
          ? '$displayName, ${context.t().currentPokemon}'
          : displayName,
      // The ink well below is excluded, so the node needs its own action.
      onTap: isCurrent ? null : openDetail,
      child: InkWell(
        onTap: isCurrent ? null : openDetail,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 100,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isCurrent
                ? typeColor.withValues(alpha: 0.15)
                : Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isCurrent ? typeColor : Colors.transparent,
              width: isCurrent ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Image.network(
                  node.spriteUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.catching_pokemon,
                    size: 40,
                    color: textColor.withValues(alpha: 0.4),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                displayName,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.w600,
                  color: isCurrent ? typeColor : textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TriggerArrow extends StatelessWidget {
  const _TriggerArrow({required this.trigger, required this.typeColor});

  final EvolutionTriggerDetail? trigger;
  final Color typeColor;

  @override
  Widget build(BuildContext context) {
    final label = trigger != null
        ? EvolutionTriggerFormatter.format(trigger!, l10n: context.t())
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: typeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: typeColor,
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Icon(
            Icons.arrow_forward_rounded,
            size: 20,
            color: typeColor.withValues(alpha: 0.7),
          ),
        ],
      ),
    );
  }
}
