import 'package:clock/clock.dart';
import 'package:en_logger/en_logger.dart';
import 'package:equatable/equatable.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Maximum capacity of the recently viewed Pokémon queue.
const int kMaxRecentPokemon = 20;

/// Maximum capacity of the recent search queries list.
const int kMaxRecentSearches = 10;

/// State for recently viewed Pokémon and recent search history.
class RecentHistoryState extends Equatable {
  const RecentHistoryState({
    this.recentPokemon = const [],
    this.recentSearches = const [],
    this.isHistoryEnabled = true,
  });

  /// Bounded list of recently viewed Pokémon (maximum [kMaxRecentPokemon]).
  final List<RecentPokemon> recentPokemon;

  /// Bounded list of recent successful search query strings.
  final List<String> recentSearches;

  /// Whether recording history is active.
  final bool isHistoryEnabled;

  RecentHistoryState copyWith({
    List<RecentPokemon>? recentPokemon,
    List<String>? recentSearches,
    bool? isHistoryEnabled,
  }) {
    return RecentHistoryState(
      recentPokemon: recentPokemon ?? this.recentPokemon,
      recentSearches: recentSearches ?? this.recentSearches,
      isHistoryEnabled: isHistoryEnabled ?? this.isHistoryEnabled,
    );
  }

  @override
  List<Object?> get props => [recentPokemon, recentSearches, isHistoryEnabled];
}

/// Manages persistent bounded history for recently viewed Pokémon and searches.
@lazySingleton
class RecentHistoryCubit extends HydratedCubit<RecentHistoryState> {
  RecentHistoryCubit(this._logger, {Clock clock = const Clock()})
    : _clock = clock,
      super(const RecentHistoryState());

  static const _prefix = 'RecentHistoryCubit';
  final EnLogger _logger;
  final Clock _clock;

  /// Records a viewed Pokémon, moving it to the front if revisited and evicting beyond [kMaxRecentPokemon].
  void addRecentPokemon(PokemonSummary pokemon) {
    if (!state.isHistoryEnabled) return;

    _logger.info(
      'Recording recent Pokemon: ${pokemon.name} (#${pokemon.id})',
      prefix: _prefix,
    );
    final entry = RecentPokemon(pokemon: pokemon, viewedAt: _clock.now());

    final updated = List<RecentPokemon>.from(state.recentPokemon)
      ..removeWhere((item) => item.pokemon.id == pokemon.id)
      ..insert(0, entry);

    if (updated.length > kMaxRecentPokemon) {
      updated.removeRange(kMaxRecentPokemon, updated.length);
    }

    emit(state.copyWith(recentPokemon: updated));
  }

  /// Records a search query, moving it to the front and evicting beyond [kMaxRecentSearches].
  void addRecentSearch(String query) {
    final trimmed = query.trim();
    if (!state.isHistoryEnabled || trimmed.isEmpty) return;

    final updated = List<String>.from(state.recentSearches)
      ..removeWhere((s) => s.toLowerCase() == trimmed.toLowerCase())
      ..insert(0, trimmed);

    if (updated.length > kMaxRecentSearches) {
      updated.removeRange(kMaxRecentSearches, updated.length);
    }

    emit(state.copyWith(recentSearches: updated));
  }

  /// Removes a single Pokémon from recently viewed history.
  void removeRecentPokemon(int id) {
    final updated = state.recentPokemon
        .where((item) => item.pokemon.id != id)
        .toList();
    emit(state.copyWith(recentPokemon: updated));
  }

  /// Removes a single query from search history.
  void removeRecentSearch(String query) {
    final updated = state.recentSearches
        .where((s) => s.toLowerCase() != query.trim().toLowerCase())
        .toList();
    emit(state.copyWith(recentSearches: updated));
  }

  /// Clears recently viewed Pokémon history.
  void clearRecentPokemon() {
    emit(state.copyWith(recentPokemon: const []));
  }

  /// Clears recent search queries.
  void clearRecentSearches() {
    emit(state.copyWith(recentSearches: const []));
  }

  /// Clears all viewing and search history.
  void clearAllHistory() {
    emit(state.copyWith(recentPokemon: const [], recentSearches: const []));
  }

  /// Enables or pauses history recording.
  void setHistoryEnabled(bool enabled) {
    _logger.info(
      'Setting history recording enabled: $enabled',
      prefix: _prefix,
    );
    emit(state.copyWith(isHistoryEnabled: enabled));
  }

  @override
  RecentHistoryState fromJson(Map<String, dynamic> json) {
    final rawPokemon = json['recentPokemon'];
    final recentPokemon = <RecentPokemon>[];
    if (rawPokemon is List) {
      for (final raw in rawPokemon) {
        if (raw is! Map<String, dynamic>) continue;
        try {
          recentPokemon.add(RecentPokemon.fromJson(raw));
        } catch (_) {
          _logger.info('Evicting corrupt history record', prefix: _prefix);
        }
        if (recentPokemon.length == kMaxRecentPokemon) break;
      }
    }
    final rawSearches = json['recentSearches'];
    final recentSearches = <String>[];
    if (rawSearches is List) {
      for (final raw in rawSearches) {
        if (raw is! String) continue;
        final trimmed = raw.trim();
        if (trimmed.isEmpty) continue;
        recentSearches.add(trimmed);
        if (recentSearches.length == kMaxRecentSearches) break;
      }
    }
    final rawEnabled = json['isHistoryEnabled'];
    final isEnabled = rawEnabled is bool ? rawEnabled : true;

    return RecentHistoryState(
      recentPokemon: recentPokemon,
      recentSearches: recentSearches,
      isHistoryEnabled: isEnabled,
    );
  }

  @override
  Map<String, dynamic> toJson(RecentHistoryState state) => {
    'recentPokemon': state.recentPokemon.map((r) => r.toJson()).toList(),
    'recentSearches': state.recentSearches,
    'isHistoryEnabled': state.isHistoryEnabled,
  };

  @override
  @disposeMethod
  Future<void> close() => super.close();
}
