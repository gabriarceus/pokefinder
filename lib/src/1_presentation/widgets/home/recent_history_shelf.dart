import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/2_application/bloc/recent_history_cubit/recent_history_cubit.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Quick-access horizontal shelf for recently viewed Pokémon and search queries.
class RecentHistoryShelf extends StatelessWidget {
  const RecentHistoryShelf({super.key, required this.onSelectQuery});

  final ValueChanged<String> onSelectQuery;

  @override
  Widget build(BuildContext context) {
    final historyState = context.watch<RecentHistoryCubit>().state;

    if (!historyState.isHistoryEnabled) return const SizedBox.shrink();

    final hasPokemon = historyState.recentPokemon.isNotEmpty;
    final hasSearches = historyState.recentSearches.isNotEmpty;

    if (!hasPokemon && !hasSearches) return const SizedBox.shrink();

    final t = context.t();
    final theme = Theme.of(context);
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      3.0,
    );
    final cardWidth = 100.0 + 40.0 * (textScale - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasSearches) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  t.recentSearches,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  context.read<RecentHistoryCubit>().clearRecentSearches();
                },
                child: Text(t.clear),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: historyState.recentSearches.map((query) {
              return InputChip(
                label: Text(query),
                onPressed: () => onSelectQuery(query),
                onDeleted: () {
                  context.read<RecentHistoryCubit>().removeRecentSearch(query);
                },
                deleteIcon: const Icon(Icons.close, size: 14),
              );
            }).toList(),
          ),
        ],
        if (hasPokemon) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  t.recentlyViewed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  context.read<RecentHistoryCubit>().clearRecentPokemon();
                },
                child: Text(t.clear),
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  for (final item in historyState.recentPokemon)
                    _RecentPokemonCard(item: item, width: cardWidth),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RecentPokemonCard extends StatelessWidget {
  const _RecentPokemonCard({required this.item, required this.width});

  final RecentPokemon item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pokemon = item.pokemon;
    final entry = pokemon.toIndexEntry();
    final displayName = context.translatePokemonIndexEntry(entry);
    final placeholder = Icon(
      Icons.catching_pokemon,
      size: 32,
      color: theme.colorScheme.primary,
    );

    void openDetail() {
      FocusManager.instance.primaryFocus?.unfocus();
      context.push(AppRoutes.pokemon(pokemon.name));
    }

    return SizedBox(
      width: width,
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Semantics(
              button: true,
              label: '${entry.dexNumberDisplay}, $displayName',
              excludeSemantics: true,
              onTap: openDetail,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: openDetail,
                child: Ink(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant.withValues(
                        alpha: 0.5,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Reserves the 48 dp height of the positioned close
                      // button so the dex number aligns with it and the sprite
                      // clears its touch target completely.
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 40),
                            child: Text(
                              entry.dexNumberDisplay,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: 56,
                        child: pokemon.spriteUrl.isNotEmpty
                            ? Image.network(
                                pokemon.spriteUrl,
                                cacheWidth:
                                    (56 *
                                            MediaQuery.devicePixelRatioOf(
                                              context,
                                            ))
                                        .round(),
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => placeholder,
                                excludeFromSemantics: true,
                              )
                            : placeholder,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        displayName,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                iconSize: 16,
                tooltip: '${context.t().removeFromHistory}: $displayName',
                icon: Icon(Icons.close, color: theme.colorScheme.outline),
                onPressed: () => context
                    .read<RecentHistoryCubit>()
                    .removeRecentPokemon(pokemon.id),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
