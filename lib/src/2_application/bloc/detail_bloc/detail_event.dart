part of 'detail_bloc.dart';

@immutable
sealed class PokemonDetailEvent extends Equatable {
  const PokemonDetailEvent();

  @override
  List<Object?> get props => [];
}

final class FetchPokemonEvent extends PokemonDetailEvent {
  const FetchPokemonEvent(this.pokemonName);

  final String pokemonName;

  @override
  List<Object?> get props => [pokemonName];
}

final class SelectPokemonFormEvent extends PokemonDetailEvent {
  const SelectPokemonFormEvent(this.form);

  final PokemonForm form;

  @override
  List<Object?> get props => [form];
}

final class RetryPokemonEncountersEvent extends PokemonDetailEvent {
  const RetryPokemonEncountersEvent();
}

final class ClearPokemonFormFailureEvent extends PokemonDetailEvent {
  const ClearPokemonFormFailureEvent();
}
