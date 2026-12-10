import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/src/1_presentation/extensions/language_ext.dart';
import 'package:pokefinder/src/1_presentation/extensions/pokemon_failure_ext.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/1_presentation/widgets/home/poke_text_field.dart';
import 'package:pokefinder/src/1_presentation/widgets/home/pokeball_widget.dart';
import 'package:pokefinder/src/1_presentation/widgets/home/recent_history_shelf.dart';
import 'package:pokefinder/src/2_application/application.dart';

import '_drawer.dart';

/// Maximum width of the search column.
const _kContentMaxWidth = 400.0;

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.text = context.read<HomeBloc>().state.userInput;
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialQuery != oldWidget.initialQuery) {
      context.read<HomeBloc>().add(SearchInputChanged(widget.initialQuery));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submitSearch([String? query]) {
    final input = (query ?? _controller.text).trim();
    if (input.isEmpty) return;
    context.read<HomeBloc>().add(SearchSubmitted(input));
  }

  void _openDetail(SearchNavigation navigation) {
    // Without unfocus the field gets focus again when the user comes back,
    // and the keyboard and the suggestions cover the buttons.
    _focusNode.unfocus();
    final nameOrId = navigation.nameOrId;
    // Consume the request, so resubmitting the same term navigates again.
    context.read<HomeBloc>().add(NavigationDone());
    context.push(AppRoutes.pokemon(nameOrId, search: nameOrId));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t();
    final hasHistory = context.select<RecentHistoryCubit, bool>((cubit) {
      final history = cubit.state;
      return history.isHistoryEnabled &&
          (history.recentPokemon.isNotEmpty ||
              history.recentSearches.isNotEmpty);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('PokéFinder')),
      drawer: const HomeDrawer(),
      body: MultiBlocListener(
        listeners: [
          BlocListener<HomeBloc, HomeBlocState>(
            listenWhen: (previous, current) =>
                current.pendingNavigation != null &&
                previous.pendingNavigation != current.pendingNavigation,
            listener: (context, state) => _openDetail(state.pendingNavigation!),
          ),
          // A `?query=` update on the already mounted route lands on the same
          // bloc; mirror it in the field without touching a focused input.
          BlocListener<HomeBloc, HomeBlocState>(
            listenWhen: (previous, current) =>
                previous.userInput != current.userInput &&
                !_focusNode.hasFocus &&
                _controller.text != current.userInput,
            listener: (context, state) => _controller.text = state.userInput,
          ),
        ],
        child: LayoutBuilder(
          builder: (context, constraints) {
            final pokeballSize = (constraints.maxHeight * 0.25).clamp(
              60.0,
              200.0,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 32).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _kContentMaxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BlocBuilder<HomeBloc, HomeBlocState>(
                          builder: (context, state) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PokeTextField(
                                  controller: _controller,
                                  focusNode: _focusNode,
                                  allEntries: state.pokemonIndex,
                                  nameIndexFailure: state.indexFailure,
                                  errorText: state.searchFailure
                                      ?.localizedMessage(context),
                                  onRetryIndex: () =>
                                      context.read<HomeBloc>().add(LoadIndex()),
                                  onChanged: (input) => context
                                      .read<HomeBloc>()
                                      .add(SearchInputChanged(input)),
                                  onSubmitted: _submitSearch,
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: state.userInput.trim().isEmpty
                                      ? null
                                      : _submitSearch,
                                  child: Text(t.searchButton),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    _focusNode.unfocus();
                                    context.push(AppRoutes.pokedex);
                                  },
                                  icon: const Icon(Icons.catching_pokemon),
                                  label: Text(t.browsePokedex),
                                ),
                              ],
                            );
                          },
                        ),
                        RecentHistoryShelf(
                          onSelectQuery: (query) {
                            _controller.text = query;
                            _submitSearch(query);
                          },
                        ),
                        if (!hasHistory) ...[
                          const SizedBox(height: 48),
                          Center(
                            child: ExcludeSemantics(
                              child: PokeBallWidget(size: pokeballSize),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
