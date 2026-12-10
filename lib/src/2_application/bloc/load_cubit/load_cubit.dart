import 'package:bloc/bloc.dart';
import 'package:en_logger/en_logger.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_state.dart';
import 'package:pokefinder/src/3_domain/entities/result.dart';
import 'package:pokefinder/src/3_domain/failures/pokemon_failure.dart';

/// Runs [_loader] and exposes its result as a [LoadState]. [load] also retries.
class LoadCubit<T> extends Cubit<LoadState<T>> {
  LoadCubit(this._loader, this._logger) : super(LoadInProgress<T>());

  static const _prefix = 'LoadCubit';

  final Future<Result<T, PokemonFailure>> Function() _loader;
  final EnLogger _logger;
  int _generation = 0;

  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_generation;
    emit(LoadInProgress<T>());
    final result = await _loader();
    if (isClosed || generation != _generation) return;

    switch (result) {
      case Err(:final failure):
        _logger.error('Failed to load $T: ${failure.message}', prefix: _prefix);
        emit(LoadFailure(failure));
      case Ok(:final value):
        emit(LoadSuccess(value));
    }
  }
}
