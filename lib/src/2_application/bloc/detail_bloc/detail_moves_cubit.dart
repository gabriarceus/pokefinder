import 'package:bloc/bloc.dart';
import 'package:en_logger/en_logger.dart';
import 'package:equatable/equatable.dart';
import 'package:pokefinder/src/2_application/bloc/detail_game_version_cubit/detail_game_version_state.dart';
import 'package:pokefinder/src/3_domain/entities/learn_method.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon.dart';
import 'package:pokefinder/src/3_domain/helpers/game_version_mappings.dart';

/// Resolves the localized display name of a move from its PokeAPI slug.
typedef MoveNameResolver = String Function(String slug);

/// Holds the current search, filter, and move list state for the moves tab.
class DetailMovesState extends Equatable {
  const DetailMovesState({
    required this.searchQuery,
    required this.selectedMethod,
    required this.selectedVersionGroup,
    required this.filteredMoves,
    required this.availableMethods,
  });

  final String searchQuery;
  final String selectedMethod;
  final String? selectedVersionGroup;
  final List<PokemonMove> filteredMoves;

  /// Learn-method filter options for the selected version group, with the
  /// "all" sentinel as the first entry.
  final List<String> availableMethods;

  @override
  List<Object?> get props => [
    searchQuery,
    selectedMethod,
    selectedVersionGroup,
    filteredMoves,
    availableMethods,
  ];

  static const _unset = Object();

  DetailMovesState copyWith({
    String? searchQuery,
    String? selectedMethod,
    Object? selectedVersionGroup = _unset,
    List<PokemonMove>? filteredMoves,
    List<String>? availableMethods,
  }) {
    return DetailMovesState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      selectedVersionGroup: identical(selectedVersionGroup, _unset)
          ? this.selectedVersionGroup
          : selectedVersionGroup as String?,
      filteredMoves: filteredMoves ?? this.filteredMoves,
      availableMethods: availableMethods ?? this.availableMethods,
    );
  }
}

/// Cubit that filters and sorts a Pokémon's moves by game version,
/// learn method, and search query.
class DetailMovesCubit extends Cubit<DetailMovesState> {
  /// Starts on the version group of [gameVersion]; see [selectGameVersion].
  DetailMovesCubit({
    required List<PokemonMove> moves,
    required MoveNameResolver moveName,
    required EnLogger logger,
    String gameVersion = DetailGameVersionState.allVersions,
  }) : _moves = moves,
       _moveName = moveName,
       _logger = logger,
       super(
         const DetailMovesState(
           searchQuery: '',
           selectedMethod: allMethodsFilter,
           selectedVersionGroup: null,
           filteredMoves: [],
           availableMethods: [allMethodsFilter],
         ),
       ) {
    selectGameVersion(gameVersion);
  }

  final List<PokemonMove> _moves;
  final MoveNameResolver _moveName;
  final EnLogger _logger;
  static const _prefix = 'DetailMovesCubit';

  /// Filter sentinel that selects moves of any learn method.
  static const allMethodsFilter = 'all';

  void updateSearchQuery(String query) {
    _emitFiltered(state.copyWith(searchQuery: query));
  }

  void updateSelectedMethod(String method) {
    _logger.info('Method filter changed to "$method"', prefix: _prefix);
    _emitFiltered(state.copyWith(selectedMethod: method));
  }

  /// Shows the moves of the version group that contains [gameVersion].
  ///
  /// [DetailGameVersionState.allVersions] selects the most recent version
  /// group of the Pokémon.
  void selectGameVersion(String gameVersion) {
    final versionGroup = gameVersion == DetailGameVersionState.allVersions
        ? GameVersionMappings.latestVersionGroup(
                _moves.map((m) => m.versionGroup),
              ) ??
              _moves.firstOrNull?.versionGroup
        : GameVersionMappings.versionGroupFor(gameVersion);
    _logger.info('Version group changed to "$versionGroup"', prefix: _prefix);

    final methods = {
      for (final move in _moves)
        if (move.versionGroup == versionGroup) move.learnMethod,
    };
    final availableMethods = [allMethodsFilter, ...methods];
    final selectedMethod = availableMethods.contains(state.selectedMethod)
        ? state.selectedMethod
        : allMethodsFilter;

    _emitFiltered(
      DetailMovesState(
        searchQuery: state.searchQuery,
        selectedMethod: selectedMethod,
        selectedVersionGroup: versionGroup,
        filteredMoves: const [],
        availableMethods: availableMethods,
      ),
    );
  }

  /// Emits [base] with its filtered moves, so one interaction emits once.
  void _emitFiltered(DetailMovesState base) {
    final filteredMoves = _filteredMoves(base);
    _logger.debug('Filtered ${filteredMoves.length} moves', prefix: _prefix);
    emit(base.copyWith(filteredMoves: filteredMoves));
  }

  List<PokemonMove> _filteredMoves(DetailMovesState base) {
    final query = base.searchQuery.toLowerCase();
    final uniqueMoves = <String, PokemonMove>{};
    for (final move in _moves) {
      if (move.versionGroup != base.selectedVersionGroup) continue;
      if (base.selectedMethod != allMethodsFilter &&
          move.learnMethod != base.selectedMethod) {
        continue;
      }
      final matchesSearch =
          move.name.toLowerCase().contains(query) ||
          _moveName(move.name).toLowerCase().contains(query);
      if (!matchesSearch) continue;

      final existing = uniqueMoves[move.name];
      if (existing == null || _prefers(move, existing)) {
        uniqueMoves[move.name] = move;
      }
    }

    final names = {for (final name in uniqueMoves.keys) name: _moveName(name)};
    return uniqueMoves.values.toList()..sort((a, b) {
      final byMethod = _methodRank(a).compareTo(_methodRank(b));
      if (byMethod != 0) return byMethod;
      if (_isLevelUp(a)) {
        final byLevel = a.levelLearnedAt.compareTo(b.levelLearnedAt);
        if (byLevel != 0) return byLevel;
      }
      final byName = names[a.name]!.compareTo(names[b.name]!);
      return byName != 0 ? byName : a.name.compareTo(b.name);
    });
  }

  /// Whether [candidate] wins over [current] for the same move name.
  ///
  /// The lowest positive level wins; otherwise the learn-method rank breaks
  /// the tie, so the result does not depend on the input order.
  static bool _prefers(PokemonMove candidate, PokemonMove current) {
    if (candidate.levelLearnedAt != current.levelLearnedAt) {
      if (candidate.levelLearnedAt == 0) return false;
      if (current.levelLearnedAt == 0) return true;
      return candidate.levelLearnedAt < current.levelLearnedAt;
    }
    final byRank = _methodRank(candidate).compareTo(_methodRank(current));
    return byRank != 0
        ? byRank < 0
        : candidate.learnMethod.compareTo(current.learnMethod) < 0;
  }

  static bool _isLevelUp(PokemonMove move) =>
      move.learnMethod == LearnMethod.levelUp.apiValue;

  /// Known learn methods in [LearnMethod] order, then every other method.
  static int _methodRank(PokemonMove move) =>
      LearnMethod.fromApi(move.learnMethod)?.index ?? LearnMethod.values.length;
}
