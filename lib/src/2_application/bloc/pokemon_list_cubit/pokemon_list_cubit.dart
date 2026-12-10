import 'package:bloc/bloc.dart';
import 'package:en_logger/en_logger.dart';
import 'package:injectable/injectable.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_state.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

/// Loads the details of an ordered list of Pokémon, one [LoadState] per name,
/// in the same order.
///
/// A failure on one entry never affects the others.
@injectable
class PokemonListCubit extends Cubit<List<LoadState<Pokemon>>> {
  PokemonListCubit(this._logger, this._repository) : super(const []);

  static const _prefix = 'PokemonListCubit';
  final EnLogger _logger;
  final IPokemonRepository _repository;
  List<String> _names = const [];
  final Map<String, Object> _requests = {};

  /// Replaces the list with [names], keeping the entry of every name already
  /// in the list and loading only the new names.
  void load(List<String> names) {
    final previous = {
      for (var i = 0; i < _names.length; i++) _names[i]: state[i],
    };
    _names = List.unmodifiable(names);
    final nameSet = names.toSet();
    _requests.removeWhere((name, _) => !nameSet.contains(name));
    emit([for (final name in names) previous[name] ?? const LoadInProgress()]);
    for (final name in nameSet) {
      if (!previous.containsKey(name)) _load(name);
    }
  }

  /// Loads the entry at [index] again, replacing a previous failure.
  void retry(int index) {
    if (index < 0 || index >= _names.length) return;
    final name = _names[index];
    _setAll(name, const LoadInProgress());
    _load(name);
  }

  Future<void> _load(String name) async {
    final request = Object();
    _requests[name] = request;
    final result = await _repository.getPokemon(name);
    if (isClosed || !identical(_requests[name], request)) return;
    _requests.remove(name);
    switch (result) {
      case Err(:final failure):
        _logger.error('Failed to load $name: $failure', prefix: _prefix);
        _setAll(name, LoadFailure(failure));
      case Ok(value: final pokemon):
        _setAll(name, LoadSuccess(pokemon));
    }
  }

  /// Sets [load] on every entry of [name]; a name no longer listed is ignored.
  void _setAll(String name, LoadState<Pokemon> load) {
    if (!_names.contains(name)) return;
    emit([
      for (var i = 0; i < _names.length; i++)
        _names[i] == name ? load : state[i],
    ]);
  }
}
