import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:en_logger/en_logger.dart';
import 'package:equatable/equatable.dart';
import 'package:injectable/injectable.dart';
import 'package:meta/meta.dart';
import 'package:pokefinder/src/2_application/helpers/log_sanitizer.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_summary.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_type.dart';
import 'package:pokefinder/src/3_domain/entities/result.dart';
import 'package:pokefinder/src/3_domain/failures/pokemon_failure.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_form_classifier.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_route_param_parser.dart';
import 'package:pokefinder/src/3_domain/repositories/i_pokemon_repository.dart';

export 'detail_moves_cubit.dart';

part 'detail_event.dart';
part 'detail_state.dart';

const _prefix = 'DetailBloc';

/// Manages the state for fetching, displaying, and switching Pokémon forms.
@injectable
class PokemonDetailBloc extends Bloc<PokemonDetailEvent, PokemonDetailState> {
  PokemonDetailBloc(this._repository, this._logger)
    : super(const PokemonDetailInitial()) {
    _registerEventHandlers();
  }

  void _registerEventHandlers() {
    on<FetchPokemonEvent>(_onFetchPokemon, transformer: restartable());
    on<SelectPokemonFormEvent>(
      _onSelectPokemonForm,
      transformer: restartable(),
    );
    on<RetryPokemonEncountersEvent>(
      _onRetryEncounters,
      transformer: restartable(),
    );
    on<ClearPokemonFormFailureEvent>(_onClearFormFailure);
  }

  final IPokemonRepository _repository;
  final EnLogger _logger;
  int _detailGeneration = 0;
  int _encountersGeneration = 0;

  FutureOr<void> _onFetchPokemon(
    FetchPokemonEvent event,
    Emitter<PokemonDetailState> emit,
  ) async {
    final canonical = parsePokemonRouteParam(event.pokemonName);
    if (canonical == null) {
      return;
    }

    final generation = ++_detailGeneration;
    _encountersGeneration++;
    emit(const PokemonDetailLoading());
    _logger.info(
      'Fetching data for Pokemon: ${sanitizeQueryForLog(canonical)}',
      prefix: _prefix,
    );
    final result = await _repository.getPokemon(canonical);

    if (emit.isDone || generation != _detailGeneration) return;

    switch (result) {
      case Err(:final failure):
        _logger.error(
          'Failed to fetch Pokemon: ${failure.message}',
          prefix: _prefix,
        );
        emit(PokemonDetailFailure(failure));
      case Ok(value: final pokemon):
        _logger.info(
          'Successfully fetched Pokemon: ${pokemon.name}',
          prefix: _prefix,
        );

        emit(PokemonDetailSuccess(pokemon: pokemon, isLoadingEncounters: true));

        add(const RetryPokemonEncountersEvent());
    }
  }

  FutureOr<void> _onRetryEncounters(
    RetryPokemonEncountersEvent event,
    Emitter<PokemonDetailState> emit,
  ) async {
    final currentState = state;
    if (currentState is! PokemonDetailSuccess) return;
    final generation = ++_encountersGeneration;

    emit(
      currentState.copyWith(isLoadingEncounters: true, encountersFailure: null),
    );

    _logger.info(
      'Retrying encounters for Pokemon: ${currentState.pokemon.name}',
      prefix: _prefix,
    );

    final encountersResult = await _repository.getEncounters(
      currentState.pokemon.locationAreaEncounters,
    );

    if (emit.isDone || generation != _encountersGeneration) return;

    final latestState = state;
    if (latestState is PokemonDetailSuccess &&
        latestState.pokemon.id == currentState.pokemon.id) {
      switch (encountersResult) {
        case Err(:final failure):
          emit(
            latestState.copyWith(
              isLoadingEncounters: false,
              encountersFailure: failure,
            ),
          );
        case Ok(value: final encounters):
          emit(
            latestState.copyWith(
              isLoadingEncounters: false,
              encounters: encounters,
              encountersFailure: null,
            ),
          );
      }
    }
  }

  FutureOr<void> _onSelectPokemonForm(
    SelectPokemonFormEvent event,
    Emitter<PokemonDetailState> emit,
  ) async {
    final currentState = state;
    if (currentState is! PokemonDetailSuccess) return;

    final generation = ++_detailGeneration;

    if (event.form.name == currentState.pokemon.name) {
      emit(
        currentState.copyWith(
          isLoadingForm: false,
          formFailure: null,
          failedForm: null,
        ),
      );
      return;
    }

    emit(
      currentState.copyWith(
        isLoadingForm: true,
        formFailure: null,
        failedForm: null,
      ),
    );

    final result = await _repository.getPokemon(event.form.name);

    if (emit.isDone || generation != _detailGeneration) return;

    final updatedState = state;
    if (updatedState is! PokemonDetailSuccess) return;

    switch (result) {
      case Err(:final failure):
        emit(
          updatedState.copyWith(
            isLoadingForm: false,
            formFailure: failure,
            failedForm: event.form,
          ),
        );
      case Ok(value: final pokemon):
        _encountersGeneration++;
        emit(
          updatedState.copyWith(
            pokemon: pokemon,
            encounters: const <PokemonEncounter>[],
            isLoadingEncounters: true,
            encountersFailure: null,
            isLoadingForm: false,
            formFailure: null,
            failedForm: null,
          ),
        );
        add(const RetryPokemonEncountersEvent());
    }
  }

  FutureOr<void> _onClearFormFailure(
    ClearPokemonFormFailureEvent event,
    Emitter<PokemonDetailState> emit,
  ) {
    final currentState = state;
    if (currentState is PokemonDetailSuccess) {
      emit(currentState.copyWith(formFailure: null, failedForm: null));
    }
  }
}
