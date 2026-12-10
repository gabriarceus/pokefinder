# Changelog

All notable changes to this project will be documented in this file, following the “Keep a Changelog” standard.

## [1.0.0-rc3] - 2026-12-10

### Added

- A 24-hour Pokémon catalog memo with shared concurrent loads, plus dependency-injection disposal for the network, storage and app cubit singletons.
- Hardened recovery and resilience: corrupt API cache recovery, nullable PokeAPI payload parsing, typed network and storage failures, stale-response guards, and safe audio playback and persisted-state parsing.
- Strict static analysis, a locale-independent coverage gate that ignores generated files, and a macOS iOS build check in CI.

### Changed

- Android release signing fails fast across single- and multi-flavor `prodRelease` Gradle tasks, and iOS dev and prod builds expose distinct names with English and Italian localizations.
- Detail, evolution, Pokédex, teams, comparison, settings and router screens now handle forms, localized search, deep links, SnackBars, and small or scaled layouts more reliably.
- Replaced `dartz` (`Either`/`Unit`) with a native Dart 3 sealed `Result<T, F>` (`Ok`/`Err`), narrowed widget rebuild scopes with `BlocSelector`, added `cacheWidth` to network images, offloaded large Dio and Hive JSON decoding to background isolates (`Isolate.run`), and switched `HiveLocalStorage` to a `LazyBox` with O(1) cache size reporting.
- Shared grid, empty-state, card and surface components keep screens consistent.
- Simplified repository, cache, audio, DTO, domain, presentation and test layers: consolidated raw PokeAPI models, split form classification from display-name formatting, replaced Cartesian evolution ARB keys with composable modifiers, standardized Material 3 bottom sheets, 4-digit dex numbers and `context.t()`, and shared widget-test helpers.
- Upgraded the Flutter SDK to 3.50.2 (Dart 3.14.2), bumped the Dart SDK constraint to `^3.14.0`, and updated project dependencies (`material_ui`, `go_router`, `hive_ce`, `bloc`, `flutter_bloc`, `bloc_concurrency`, `hydrated_bloc`, `build_runner`, and `injectable_generator`).

### Fixed

- Localized form and evolution names, Italian copy, slug translators and log redaction.
- Malformed persisted favorites, history, preferences and teams no longer wipe valid records; playback and cache failures no longer wedge loading or hide network errors.
- Replaced static Mega whitelists with `kGen6MegaSpecies` so all PokeAPI Mega forms (including *Legends: Z-A*) appear with accurate Gen 6 vs Gen 9+ generation attribution, and preserved qualifiers on multi-form G-Max and battle variants.
- Restored screen-reader tap activation across interactive cards, cry playback, type chips, sprite gallery tiles and recent-history cards.
- Wired the active UI locale into Pokédex Browse filtering, fixed offline catalog retry backoff and Hive lock serialization, fixed `coverage.sh` dropping hand-written `*g.dart` files, and eliminated the `SIGPIPE` race in the CI iOS detection step.

### Removed

- `flutter_spinkit`, `dartz`, `flutter_localizations`, the obsolete `appLocalizationsDelegates` helper, redundant domain/application/widget wrappers and barrels, brittle configuration meta-tests, and stale configuration.

## [1.0.0-rc2] - 2026-11-14

### Added

- Browsable Pokédex with search and filters; richer Pokémon details with alternate forms, evolution chains, sprite galleries and shareable deep links.
- Favorites, recent history, local teams, side-by-side comparison, an offline type matchup calculator and personalization settings.
- MIT license, contributor documentation and CI quality checks.

### Changed

- Enabled Android Built-in Kotlin and upgraded project dependencies (`package_info_plus`, `url_launcher`, `go_router`, `equatable`, `injectable`, `en_logger`, and codegen tooling).
- Replaced four duplicate load cubits with one generic load cubit and one shared inline error card; shared headings, empty states and link and comparison actions.
- Simplified application and repository architecture, shared data models and UI components; improved caching, localization, theming and navigation.
- Upgraded the Flutter SDK to 3.50.0 (migrating Material imports and localization delegates to `material_ui`), Gradle to 9.9.1, Android Gradle Plugin to 9.5.1, and Kotlin to 2.4.21.

### Fixed

- Detail screen: Pokémon names match the Pokédex cards, the evolution chain marks forms, "Copy link" copies the `pokefinder://` deep link, and stat screen reader labels are localized.
- Detail tabs keep their loaded data and the moves search when the user changes tab.
- Detail-route replacement, saved cry volume, stale comparison and search results, and persistent comparison notices.
- Game version names for the current PokeAPI version groups (DLCs, Brilliant Diamond/Shining Pearl, Japanese releases, Legends: Z-A), and the Italian name of Giratina's Origin Forme.
- Layout and accessibility issues, audio playback, error recovery and cache handling; improved offline behavior and recovery from corrupt stored records.
- Offline Pokédex: the cached index is never evicted, and an offline copy shows the offline banner.
- Search and filter behavior, alternate-form loading, evolution details and localized names.

### Removed

- Redundant architecture layers, unused dependencies and unnecessary permissions.

## [1.0.0-rc1] - 2026-09-02

### Added

- Autocomplete suggestions while typing a Pokémon name.
- Detail screen with a tabbed layout: info, stats, moves, items & games.
- Encounter locations, held items and game indices.
- Hive-backed local storage, and a feature-agnostic `DataRepository` exposing `cacheFirst`, `networkFirst` and `networkOnly` fetch strategies.
- Italian translation databases for abilities, moves and locations, with a translation helper.
- Language selection from the settings drawer, and a clear-cache action.
- Mock repository, registered under its own dependency injection environment.
- Move detail sheet, and selection of alternate forms and shiny sprites.
- Pokémon cry playback, behind a `CryAudioController` domain abstraction.
- Pokémon stats with computed minimum and maximum values.
- Test suite covering domain helpers, blocs, repositories and widgets.
- Typed `json_serializable` models for the PokeAPI payloads.

### Changed

- Replaced `http` with `dio`, adding a logging interceptor for API calls.
- Replaced magic strings with enums: `StatKind`, `LearnMethod`, `PokemonType`.
- Replaced stringly-typed errors with a sealed `PokemonFailure` carried through bloc states, mapping HTTP status codes to typed failures.
- Restructured the project into numbered Clean Architecture layers.
- Split the monolithic detail page into per-tab widgets and shared components.
- Upgraded the pinned Flutter SDK and the project dependencies.

### Fixed

- Bloc not provided to the form selection bottom sheet.
- Internet permission missing in release builds.
- iOS playback of `.ogg` cries, using media_kit as the audio backend.
- Pokémon name shown when displaying alternate forms.
- Resource leaks, network and cache robustness, and search input normalization.

### Removed

- `http` dependency, superseded by `dio`.
- Unknown form entry from the API fetch.

## [0.1.0] - 2025-04-25

### Added

- Detail view for individual Pokémon.
- Initial public release of PokéFinder.
- Language switching support (English/Italian) with HydratedBloc persistence.
- Routing with GoRouter.
- Search functionality for Pokémon by name.

### Changed

- Organized dependency injection in `main.dart`.
- Refactored `language.dart` for simpler `Language` model.
- Updated UI layout for home and detail pages.

### Fixed

- Correct initialization of `WidgetsFlutterBinding` before HydratedBloc storage setup.
- Fixed navigation edge cases in `HomeBloc` listener.
- Resolved language persistence issue on app restart.
