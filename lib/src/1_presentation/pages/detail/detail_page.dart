import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/src/1_presentation/di/presentation_bloc_factory.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/helpers/comparison_toggle.dart';
import 'package:pokefinder/src/1_presentation/helpers/pokemon_link_copy.dart';
import 'package:pokefinder/src/1_presentation/pages/teams/add_to_team_sheet.dart';
import 'package:pokefinder/src/1_presentation/theme/readable_color.dart';
import 'package:pokefinder/src/1_presentation/widgets/contrasting_text_color.dart';
import 'package:pokefinder/src/1_presentation/widgets/type_color_scheme.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '_app_bar.dart';
import 'failure.dart';
import 'tabs/detail_info_tab.dart';
import 'tabs/detail_items_games_tab.dart';
import 'tabs/detail_moves_tab.dart';
import 'tabs/detail_stats_tab.dart';
import 'widgets/detail_header.dart';
import 'widgets/form_selection_bottom_sheet.dart';

/// Height of the tab bar: a 72 dp icon-and-text tab plus the rounded top of
/// the content card.
const _kTabBarHeight = 72.0 + 8;

/// Detail screen displaying data for a single Pokémon, identified by [pokemonName].
class PokemonDetailPage extends StatefulWidget {
  const PokemonDetailPage({
    super.key,
    required this.pokemonName,
    this.searchQuery,
  });

  final String pokemonName;
  final String? searchQuery;

  @override
  State<PokemonDetailPage> createState() => _PokemonDetailPageState();
}

class _PokemonDetailPageState extends State<PokemonDetailPage> {
  final CryAudioController _audioController = resolveCryAudioController();
  bool _showShiny = false;

  @override
  void dispose() {
    _audioController.dispose();
    super.dispose();
  }

  /// Runs once per loaded Pokémon, not on later emissions for the same one.
  Future<void> _onPokemonLoaded(
    BuildContext context,
    PokemonDetailSuccess state,
  ) async {
    context.read<RecentHistoryCubit>().addRecentPokemon(state.summary);

    final query = widget.searchQuery?.trim() ?? '';
    if (query.isNotEmpty) {
      context.read<RecentHistoryCubit>().addRecentSearch(query);
    }

    await _audioController.stop();
    if (!context.mounted) return;
    final preferences = context.read<PreferencesCubit>().state;
    await _audioController.setVolume(preferences.cryVolume);
    if (!context.mounted) return;
    final current = context.read<PokemonDetailBloc>().state;
    if (current is! PokemonDetailSuccess ||
        current.pokemon.id != state.pokemon.id) {
      return;
    }

    if (preferences.autoPlayCry && state.pokemon.cry.isNotEmpty) {
      unawaited(_audioController.play(state.pokemon.cry));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<PokemonDetailBloc, PokemonDetailState>(
          listenWhen: (previous, current) =>
              current is PokemonDetailSuccess &&
              (previous is! PokemonDetailSuccess ||
                  previous.pokemon.id != current.pokemon.id),
          listener: (context, state) =>
              _onPokemonLoaded(context, state as PokemonDetailSuccess),
        ),
        BlocListener<PokemonDetailBloc, PokemonDetailState>(
          listenWhen: (previous, current) =>
              current is PokemonDetailSuccess &&
              current.formFailure != null &&
              (previous is! PokemonDetailSuccess ||
                  previous.formFailure != current.formFailure),
          listener: (context, state) {
            final success = state as PokemonDetailSuccess;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  persist: false,
                  content: Text(success.formFailure!.localizedMessage(context)),
                  action: success.failedForm == null
                      ? null
                      : SnackBarAction(
                          label: context.t().retryButton,
                          onPressed: () {
                            if (!context.mounted) return;
                            context.read<PokemonDetailBloc>().add(
                              SelectPokemonFormEvent(success.failedForm!),
                            );
                          },
                        ),
                ),
              );
          },
        ),
      ],
      child: BlocBuilder<PokemonDetailBloc, PokemonDetailState>(
        builder: (context, state) => switch (state) {
          PokemonDetailInitial() ||
          PokemonDetailLoading() => const _DetailLoading(),
          PokemonDetailFailure() => DetailFailure(
            state: state,
            pokemonName: widget.pokemonName,
          ),
          PokemonDetailSuccess() => _DetailSuccessView(
            success: state,
            audioController: _audioController,
            showShiny: _showShiny,
            onShinyChanged: (value) => setState(() => _showShiny = value),
          ),
        },
      ),
    );
  }
}

class _DetailSuccessView extends StatelessWidget {
  const _DetailSuccessView({
    required this.success,
    required this.audioController,
    required this.showShiny,
    required this.onShinyChanged,
  });

  final PokemonDetailSuccess success;
  final CryAudioController audioController;
  final bool showShiny;
  final ValueChanged<bool> onShinyChanged;

  void _showFormSelectionBottomSheet(BuildContext context) {
    final bloc = context.read<PokemonDetailBloc>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return BlocProvider.value(
          value: bloc,
          child: FormSelectionBottomSheet(
            showShiny: showShiny,
            onShinyChanged: onShinyChanged,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = success.pokemon;
    final summary = success.summary;
    final isFavorite = context.select<FavoritesCubit, bool>(
      (cubit) => cubit.isFavorite(summary.id),
    );
    final isInComparison = context.select<ComparisonCubit, bool>(
      (cubit) => cubit.isSelected(summary.id),
    );

    final typeColor = TypeColorScheme.getColorFromType(pokemon.type1);
    final textColor = contrastingTextColor(typeColor);
    final accentColor = typeColor.readableOn(Theme.of(context).brightness);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final topPadding = MediaQuery.paddingOf(context).top;
    final headerHeight = (screenHeight * 0.3).clamp(120.0, 220.0);

    return BlocProvider<DetailGameVersionCubit>(
      create: (_) =>
          DetailGameVersionCubit()
            ..initialize(pokemon, encounters: success.encounters),
      child: BlocListener<PokemonDetailBloc, PokemonDetailState>(
        listenWhen: (prev, curr) =>
            prev is PokemonDetailSuccess &&
            curr is PokemonDetailSuccess &&
            (prev.pokemon.id != curr.pokemon.id ||
                prev.encounters != curr.encounters),
        listener: (context, state) {
          final current = state as PokemonDetailSuccess;
          context.read<DetailGameVersionCubit>().initialize(
            current.pokemon,
            encounters: current.encounters,
          );
        },
        child: DefaultTabController(
          length: 4,
          child: Scaffold(
            bottomNavigationBar: success.isLoadingForm
                ? const SafeArea(child: LinearProgressIndicator())
                : null,
            body: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverOverlapAbsorber(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                    context,
                  ),
                  sliver: DetailAppBar(
                    backgroundColor: typeColor,
                    foregroundColor: textColor,
                    expandedHeight:
                        kToolbarHeight + headerHeight + _kTabBarHeight,
                    background: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: TypeColorScheme.gradient(
                          pokemon.type1,
                          pokemon.type2,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          topPadding + kToolbarHeight,
                          16,
                          _kTabBarHeight + 8,
                        ),
                        child: DetailHeader(
                          selectedFormName: pokemon.name,
                          pokemonId: pokemon.id,
                          speciesName: pokemon.speciesName,
                          type1: pokemon.type1,
                          type2: pokemon.type2,
                          textColor: textColor,
                          showShiny: showShiny,
                          spriteDefault: pokemon.artworkDefault,
                          spriteShiny: pokemon.artworkShiny,
                        ),
                      ),
                    ),
                    bottom: _DetailTabBar(accentColor: accentColor),
                    showShiny: showShiny,
                    isStale: pokemon.isStale,
                    isFavorite: isFavorite,
                    onToggleFavorite: () => context
                        .read<FavoritesCubit>()
                        .toggleFavorite(success.summary),
                    onToggleShiny: () => onShinyChanged(!showShiny),
                    onShare: () => copyPokemonLink(context, summary.name),
                    isInComparison: isInComparison,
                    onCompare: () => toggleComparison(context, summary),
                    onTeam: () => showAddToTeamSheet(context, success.summary),
                  ),
                ),
              ],
              // The type color is the only accent inside the content card.
              body: Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: Theme.of(context).colorScheme.copyWith(
                    primary: accentColor,
                    onPrimary: contrastingTextColor(accentColor),
                    // Tonal buttons and selected chips read this role.
                    secondaryContainer: Color.alphaBlend(
                      typeColor.withValues(alpha: 0.24),
                      Theme.of(context).colorScheme.surface,
                    ),
                    onSecondaryContainer: Theme.of(context)
                        .colorScheme
                        .onSurface,
                  ),
                ),
                child: TabBarView(
                  children: [
                    _KeepAlive(
                      child: DetailInfoTab(
                        pokemon: pokemon,
                        audioController: audioController,
                        onFormTap: () => _showFormSelectionBottomSheet(context),
                        selectedFormName: pokemon.name,
                      ),
                    ),
                    _KeepAlive(child: DetailStatsTab(pokemon: pokemon)),
                    _KeepAlive(child: DetailMovesTab(pokemon: pokemon)),
                    _KeepAlive(
                      child: DetailItemsGamesTab(
                        pokemon: pokemon,
                        encounters: success.encounters,
                        isLoadingEncounters: success.isLoadingEncounters,
                        encountersFailure: success.encountersFailure,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The detail screen's tab bar on the rounded top of the content card.
class _DetailTabBar extends StatelessWidget implements PreferredSizeWidget {
  const _DetailTabBar({required this.accentColor});

  final Color accentColor;

  @override
  Size get preferredSize => const Size.fromHeight(_kTabBarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = context.t();
    final labelStyle = theme.textTheme.labelMedium;
    return Container(
      padding: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: TabBar(
        indicatorColor: accentColor,
        labelColor: accentColor,
        unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
        labelStyle: labelStyle?.copyWith(fontWeight: FontWeight.bold),
        unselectedLabelStyle: labelStyle,
        // The default 16 dp padding clips Italian "Statistiche" on 320 dp.
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        dividerColor: Colors.transparent,
        tabs: [
          Tab(text: t.tabInfo, icon: const Icon(Icons.info_outline)),
          Tab(text: t.tabStats, icon: const Icon(Icons.bar_chart)),
          Tab(text: t.tabMoves, icon: const Icon(Icons.bolt)),
          Tab(text: t.tabItemsGames, icon: const Icon(Icons.category_outlined)),
        ],
      ),
    );
  }
}

/// Keeps [child] alive inside a [TabBarView] while its tab is off screen.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Loading page of the detail screen, with a back button.
class _DetailLoading extends StatelessWidget {
  const _DetailLoading();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
          Text(context.t().loading),
        ],
      ),
    );
  }
}
