part of 'pokedex_bloc.dart';

/// Base event for all Pokédex discovery state transitions.
@immutable
sealed class PokedexEvent extends Equatable {
  const PokedexEvent();

  @override
  List<Object?> get props => [];
}

/// Requests fetching the Pokémon catalog index.
final class PokedexFetchIndexEvent extends PokedexEvent {
  const PokedexFetchIndexEvent({this.forceRefresh = false});

  final bool forceRefresh;

  @override
  List<Object?> get props => [forceRefresh];
}

/// Updates the active search query for the Pokédex index.
final class PokedexSearchQueryChangedEvent extends PokedexEvent {
  const PokedexSearchQueryChangedEvent(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

/// Toggles inclusion of a [PokemonType] in the active type filters.
final class PokedexTypeFilterToggledEvent extends PokedexEvent {
  const PokedexTypeFilterToggledEvent(this.type);

  final PokemonType type;

  @override
  List<Object?> get props => [type];
}

/// Updates the selected generation filter (1-9, or null for all).
final class PokedexGenerationFilterChangedEvent extends PokedexEvent {
  const PokedexGenerationFilterChangedEvent(this.generation);

  final int? generation;

  @override
  List<Object?> get props => [generation];
}

/// Updates the Pokédex sort order strategy.
final class PokedexSortOrderChangedEvent extends PokedexEvent {
  const PokedexSortOrderChangedEvent(this.sortOrder);

  final PokedexSortOrder sortOrder;

  @override
  List<Object?> get props => [sortOrder];
}

/// Updates the alternate form category filter mode.
final class PokedexFormFilterChangedEvent extends PokedexEvent {
  const PokedexFormFilterChangedEvent(this.formFilter);

  final PokedexFormFilter formFilter;

  @override
  List<Object?> get props => [formFilter];
}

/// Toggles inclusion of cosmetic and costume variant forms.
final class PokedexCosmeticToggleChangedEvent extends PokedexEvent {
  const PokedexCosmeticToggleChangedEvent(this.includeCosmeticForms);

  final bool includeCosmeticForms;

  @override
  List<Object?> get props => [includeCosmeticForms];
}

/// Clears all active filters and resets sort to default.
final class PokedexClearFiltersEvent extends PokedexEvent {
  const PokedexClearFiltersEvent();
}

/// Selects a random Pokémon from the current catalog for navigation.
final class PokedexSelectRandomPokemonEvent extends PokedexEvent {
  const PokedexSelectRandomPokemonEvent();
}

/// Resets the one-time random navigation target after navigation completes.
final class PokedexRandomNavigationDoneEvent extends PokedexEvent {
  const PokedexRandomNavigationDoneEvent();
}

/// Updates the active UI language code used for localized search matching.
final class PokedexLocaleChangedEvent extends PokedexEvent {
  const PokedexLocaleChangedEvent(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => [languageCode];
}
