# PokeFinder Improvements Plan

## 1. How to use

Work through **one checkpoint per session** on branch `feat/improvements`.

All relative paths in this document are rooted at the repository root (`docs/improvements/plan.md` and `docs/improvements/audit_report.md` are temporary branch files to delete before squash-merging into `main`).

Before starting a checkpoint, confirm you are on branch `feat/improvements` with a clean working tree (`git status --short`), then read section 9 (Progress log) and section 8 (Open questions).

At the end of every checkpoint, run all verification checks (§5), review the diff, update section 9 (Progress log), create **one local git commit** (no push, no AI attribution), give the user a very brief human-readable recap in Italian, and **stop** so the user can review and push before starting the next checkpoint.

The self-contained starter prompt for executing agents (including external/local models) is in section 10 (Hand-off prompt).

## 2. Goal and scope

### In scope

Fix every confirmed Major and Minor defect from `docs/improvements/audit_report.md`, apply all user-confirmed improvements, harden static analysis and CI/release safeguards, and remove confirmed dead code.

### Out of scope

- New user-facing product features beyond fixing existing screens and behaviors.
- Adding new PokeAPI endpoints or changing the existing four-layer architecture.
- Legacy data migration for pre-lineage `PokemonSummary` records (`user decision`: keep the current canonical fallback).
- Running release builds (`flutter build ... --release`), tagging (`scripts/post_build.dart`), pushing (`git push`), or regenerating `canonical_species_data.dart` (`scripts/generate_canonical_table.dart`).

## 3. Sources

- Audit findings and file-level evidence: `docs/improvements/audit_report.md`.
- Repository context and commands: `docs/ai/context.md`.
- Project Flutter/Dart conventions: `docs/ai/skills/flutter-project-conventions.md`.
- Localization policy: `docs/localization_policy.md`.
- Logging and redaction policy: `docs/logging_policy.md`.
- Optional host skills (use when available in the active host; repo docs above are sufficient otherwise): `flutter-conventions`, `reviewing-code-changes`, `writing-code-comments`.

## 4. Contract and domain rules

| Area | Rule / Invariant | Source |
|---|---|---|
| PokeAPI catalog & forms | `/api/v2/pokemon?limit=100000&offset=0` is the single index source for Pokédex browse, quick search, and species form grouping; vestigial `-mega` entries outside `kMegaEvolutionSpecies` never appear in browsing, search, or forms | Repo policy / PokeAPI contract |
| PokeAPI nullable fields | `cries.latest`, `cries`, `height`, and `weight` may be `null` in PokeAPI v2 payloads and must parse without failing the Pokémon load | PokeAPI contract |
| Multi-variant names & battle badges | Multi-variant regional and G-Max forms keep their sub-form qualifier in parentheses (e.g. `tauros-paldea-combat-breed` -> EN `Paldean Tauros (Combat Breed)` / IT `Tauros di Paldea (Combat Breed)`, `darmanitan-galar-zen` -> EN `Galarian Darmanitan (Zen)` / IT `Darmanitan di Galar (Zen)`, `urshifu-rapid-strike-gmax` -> EN `Gigantamax Urshifu (Rapid Strike)` / IT `Urshifu Gigamax (Rapid Strike)`); battle-mode badges strip the canonical parent species prefix instead of taking only the final hyphen token (e.g. `ogerpon-wellspring-mask` -> `WELLSPRING MASK`, `urshifu-rapid-strike` -> `RAPID STRIKE`, `oricorio-pom-pom` -> `POM POM`, `toxtricity-low-key` -> `LOW KEY`) | Audit finding / Agent choice |
| Pokédex numeric search | Numeric queries match by prefix on raw ID, parent species ID, and formatted `#` IDs (`#004` matches Charmander, `25` matches `25` and `250..259`, and `25` never matches `125` or `1025`) | Audit finding / Agent choice |
| Durable vs disposable storage | User state (`HydratedStorage` in documents dir) stays isolated from API cache (`HiveLocalStorage` in temp dir); a corrupt API cache recovers automatically and never blocks online loads or cache clearing | Repo policy / Audit finding |
| Persisted user JSON | Invalid or wrong-typed fields in `HydratedCubit.fromJson` fall back per field or evict only the corrupt item; one bad field never wipes valid user records; `PokemonSummary.fromJson` keeps canonical fallback without legacy lineage inference | Repo policy / User decision |
| Audio playback | Runtime and iOS `just_audio_media_kit` playback errors transition state to `unavailable` immediately; concurrent calls never wedge `loading: true`; player exceptions never escape unhandled | Audit finding |
| Async state transitions | Superseded bloc fetches drop stale emissions; async cubit calls guard `isClosed` and discard stale completions | Repo policy / Audit finding |
| Localization fallback | Every slug translator returns a database translation when present and falls back to title-cased English with no raw hyphens or ALL-CAPS strings; no hardcoded English words inside Italian templates | Repo policy |
| Logging privacy | Free-form user input (search queries, team names) passes through `sanitizeQueryForLog`; verbose HTTP headers and bodies truncate at `LoggingInterceptor.maxPayloadLength`; automated checks enforce redaction and truncation | Repo policy |
| UI actions & SnackBars | Action SnackBars set `persist: false` and never dereference a deactivated `BuildContext`; active text fields unfocus before navigation pushes | Repo policy / Audit finding |
| Loading indicator | Detail loading uses Material 3 `CircularProgressIndicator`; `flutter_spinkit` is removed from `pubspec.yaml` | User decision |
| Static analysis | `analysis_options.yaml` enables `strict-casts`, `strict-inference`, `strict-raw-types`, `unawaited_futures`, `cancel_subscriptions`, `close_sinks`, and `avoid_dynamic_calls` (`discarded_futures` is omitted to avoid noisy Flutter sync-callback churn) | User decision |
| Coverage gate | `scripts/coverage.sh` excludes generated files (`*.g.dart`, `app_localizations*.dart`, `bootstrap.config.dart`, `canonical_species_data.dart`) and runs locale-independently (`LC_ALL=C`) | User decision / Audit finding |
| Release signing & flavors | Android `prodRelease` fails fast if full release signing is missing; debug fallback is restricted to `devRelease`; iOS `dev` and `prod` expose distinct display names (`Pokefinder Dev` vs `Pokefinder`) across all six build configurations and declare `en` + `it` localizations | Audit finding |

## 5. Global rules

- **Branch and Git workflow (`user decision`):** Work exclusively on `feat/improvements`. At the end of each checkpoint (after all checks pass, diff is reviewed, and section 9 is updated), stage all changes for that checkpoint and create **one local git commit** with an imperative English commit message and **no AI co-author or attribution lines**. **Never** run `git push`, `git commit --amend`, or create tags. Stop immediately after committing and wait for the user to push before starting the next checkpoint.
- **Project rules:** Follow `docs/ai/context.md`, `docs/ai/skills/flutter-project-conventions.md`, `docs/localization_policy.md`, and `docs/logging_policy.md` as authoritative. Never hand-edit generated files (`*.g.dart`, `lib/bootstrap.config.dart`, `lib/l10n/app_localizations*.dart`, `lib/src/3_domain/helpers/canonical_species_data.dart`).
- **Verification commands:** Format touched Dart files (`fvm dart format <files>`), run `fvm flutter analyze --fatal-infos`, and run `fvm flutter test`. Run `bash scripts/coverage.sh 70` when coverage or scripts change (and at the final checkpoint). After ARB or `@JsonSerializable`/`@injectable` edits, run `fvm flutter gen-l10n` and `fvm dart run build_runner build`, verify `untranslated_messages.txt` is `{}`, and check `git status` for unexpected generated diffs.
- **Changelog:** Record only meaningful consolidated improvements under `## [Unreleased]` in `CHANGELOG.md` during Checkpoint 12. Never edit released version sections.
- **Temporary files:** Keep planning and audit files inside `docs/improvements/`; the user removes them before squash-merging into `main`.

## 6. Checkpoints

### Checkpoint 1 — Storage, Cache, Network, DTOs, and Startup Resilience

**Starting points (candidates — inspect for related code):** `lib/src/4_repository/datasources/implementations/hive_local_storage.dart`, `poke_api_cache.dart`, `dio_api_client.dart`, `lib/src/4_repository/models/raw_pokemon/`, `lib/src/4_repository/repositories/pokemon_repository_impl.dart`, `lib/main.dart`, `lib/bootstrap.dart`, `lib/bootstrap/mobile_storage_initializer.dart`, `lib/src/1_presentation/pages/startup_error/startup_error_page.dart`.

**Required behavior:**
- Recover automatically when the Hive API cache box is corrupt on open or clear by deleting the corrupt box from disk, resetting `_accessOrder` and `_pinnedKeys`, and reopening a clean box (`audit finding`).
- Fix `HiveLocalStorage.clear()` and `delete()` to mutate `_accessOrder` and `_pinnedKeys` only after `await _getBox()` and the box operation so pre-open calls never leave ghost LRU keys (`audit finding`).
- Fix `HiveLocalStorage._evictLru()` to skip and purge keys where `!box.containsKey(key)`, evict inside a `while` loop, and serialize concurrent `write()` calls so `box.length` never exceeds `_maxEntries` (`audit finding`).
- Guard `readEntry` and post-clear `delete` calls in `PokeApiCache` with `try/catch` so storage failures never abort online fetches, never mask network errors during `forceRefresh`, and never fail a successful fetch (`audit finding`).
- Clear `_inFlight` inside `PokeApiCache.clear()`, prevent a slow pre-clear `_persist` from deleting a newer post-clear entry for the same URL, and persist once per shared request instead of once per joined caller (`audit finding`).
- In `DioApiClient`, rethrow `e.error` when a `DioException` wraps `FormatException` (mapping to `InvalidResponseFailure`) and treat wrapped `SocketException` as `isConnectionError: true` (mapping to `NetworkUnavailableFailure`) (`audit finding`).
- Update `RawPokemon` and `Cries` so `cries`, `cries.latest`, `height`, and `weight` accept `null` (defaulting missing cry to `''` and missing height/weight to `0.0`), drop unused required raw DTO fields (`RawGameIndex.gameIndex`, `StatContainer.effort`, `Stat.url`), and regenerate `*.g.dart` (`PokeAPI contract` / `repo policy`).
- Normalize move flavor text with `TextNormalizer.cleanPokeApiText` inside `PokemonRepositoryImpl.getMoveDetail` and map `FileSystemException` to `StorageFailure` in `_toFailure` (`audit finding`).
- Guard `bootstrap()` against concurrent re-entry when the user taps Retry repeatedly on startup error, handle `HydratedStorage` re-initialization safely after partial startup failure, log startup errors with stack traces in debug mode, and register a `Bloc.observer` forwarding `onError` to `EnLogger` (`audit finding`).
- Protect all changed cache recovery, LRU cap/ghost-key, `DioApiClient` unknown-wrapping, nullable DTO parsing, `getAbilityDetail` repository mapping, and startup retry behaviors with automated tests (`repo policy`).

**Acceptance criteria:**
- Corrupting or clearing `HiveLocalStorage` before first open succeeds cleanly and keeps `box.length <= maxEntries` under concurrent writes.
- A storage read error during `PokeApiCache.get` falls back cleanly to network; a `forceRefresh` network failure is never replaced by a storage error.
- `RawPokemon.fromJson` parses `cries: {"latest": null, "legacy": null}` and nullable `height`/`weight`; `getAbilityDetail` repository deserialization and error mapping are covered by tests.
- `DioApiClient` maps `DioExceptionType.unknown` wrapping `FormatException` to `InvalidResponseFailure` and wrapping `SocketException` to `NetworkUnavailableFailure`.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 2 — Audio Playback Reliability and Hydrated Persistence Safety

**Starting points (candidates):** `lib/src/4_repository/services/cry_audio_controller_impl.dart`, `lib/src/2_application/bloc/favorites_cubit/favorites_cubit.dart`, `recent_history_cubit.dart`, `preferences_cubit.dart`, `language_cubit.dart`, `lib/src/3_domain/entities/favorite_pokemon.dart`, `recent_pokemon.dart`, `pokemon_summary.dart`, `pokemon_team.dart`.

**Required behavior:**
- Subscribe to `_player.errorStream` in `JustAudioCryController` (and cancel it in `dispose()`) so runtime and iOS `just_audio_media_kit` playback/decode failures immediately mark `_unavailable = true`, `_loading = false`, and emit (`audit finding`).
- Require `!_loading && _player.processingState != ProcessingState.idle` before taking `JustAudioCryController.play()`'s fast path so concurrent `play(sameUrl)` while loading never wedges `_loading = true` (`audit finding`).
- Wrap `_player.play()`, `seek()`, `stop()`, and `setVolume()` calls in `try/catch` (logging errors and setting `_unavailable = true` on playback failures) and call `_player.stop()` (ignoring errors) on `_load()` timeout (`audit finding`).
- Replace unsafe `as T?` casts with runtime `is` checks across `FavoritesCubit.fromJson`, `RecentHistoryCubit.fromJson`, `PreferencesCubit.fromJson`, `LanguageCubit.fromJson`, `FavoritePokemon.fromJson`, and `RecentPokemon.fromJson` so one malformed field never throws `TypeError` and triggers `HydratedBloc` storage wipe (`audit finding` / `repo policy`).
- Validate `cryVolume` with `isFinite` in both `PreferencesCubit.setCryVolume` and `fromJson` so `NaN` or infinity never breaks serialization (`audit finding`).
- In `RecentHistoryCubit.fromJson`, filter `recentSearches` to trimmed non-empty strings (`whereType<String>()`) and cap hydrated lists to `kMaxRecentPokemon` and `kMaxRecentSearches` (`audit finding`).
- In `PokemonSummary.fromJson`, reject `parentSpeciesId <= 0` and normalize blank `parentSpeciesName` to `null` while keeping the current canonical fallback (`user decision`); in `PokemonTeam.fromJson`, accept only scalar string/numeric `id` values instead of stringifying maps or booleans (`audit finding`).
- Protect `errorStream` failures, concurrent `play()` while loading, timeout cleanup, player method exceptions, and corrupt-type JSON hydration across all affected cubits and entities (`repo policy`).

**Acceptance criteria:**
- Emitting an error on `errorStream` transitions `CryPlaybackState` to `unavailable: true, loading: false`.
- Calling `play(sameUrl)` while `_load` is in flight never leaves `loading: true` after completion; player exceptions never escape unhandled.
- Passing wrong types for any top-level or nested JSON field to `FavoritesCubit`, `RecentHistoryCubit`, `PreferencesCubit`, or `LanguageCubit` returns a valid state preserving all valid records without throwing `TypeError`; `NaN` volume defaults cleanly.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 3 — Application Concurrency, State Hygiene, and Logging Privacy

**Starting points (candidates):** `lib/src/2_application/bloc/preferences_cubit/preferences_cubit.dart`, `pokemon_list_cubit.dart`, `load_cubit.dart`, `pokedex_bloc.dart`, `home_bloc.dart`, `pokemon_form_details_cubit.dart`, `detail_bloc.dart`, `detail_event.dart`, `detail_state.dart`, `detail_moves_cubit.dart`, `teams_cubit.dart`, `language_cubit.dart`, `lib/src/4_repository/interceptors/logging_interceptor.dart`, `docs/logging_policy.md`, `test/release_hardening_test.dart`.

**Required behavior:**
- Add `isClosed` guards after every `await` and a shared generation counter in `PreferencesCubit` so closed cubits never emit and an older `refreshCacheSize()` cannot overwrite `0` after `clearCache()` (`audit finding`).
- Add per-name request tokens in `PokemonListCubit` so stale failures cannot overwrite newer loads on retry or remove+re-add, and return early from `_setAll()` when the name is no longer in `_names` (`audit finding`).
- Guard `LoadCubit.load()` with an entry `isClosed` check and a generation counter so overlapping retries never overwrite `LoadSuccess` with a stale `LoadFailure` (`audit finding`).
- Register `PokedexBloc._onFetchIndex` and `HomeBloc._onLoadIndex` with `transformer: restartable()` and check `if (emit.isDone) return;` immediately after `await` (`repo policy` / `audit finding`).
- Guard `PokemonFormDetailsCubit.load()` with `isClosed` at entry and skip form names already present in `state` (`agent choice`).
- Add `_unset` sentinel support for `PokemonDetailSuccess.encounters` and `DetailMovesState.selectedVersionGroup` (`audit finding`).
- Combine `DetailMovesCubit` filter updates and filtering into one consistent `emit` per interaction, and break `levelLearnedAt == 0` deduplication ties deterministically using learn-method rank (`audit finding`).
- Make `PokemonDetailBloc` event handlers private, convert `PokemonDetailEvent` to a `sealed class ... extends Equatable` (keeping `ClearPokemonFormFailureEvent` for Checkpoint 6), and simplify redundant fallbacks in `PokemonDetailSuccess.summary` (`repo policy` / `audit finding`).
- Narrow unnecessary Flutter/Material imports in `2_application/` (`package:bloc/bloc.dart` in pure cubits; `dart:ui` in `LanguageCubit`) (`agent choice`).
- Wrap `TeamsCubit` user team names and `PokedexBloc._applyFilters` query with `sanitizeQueryForLog`; truncate verbose request headers in `LoggingInterceptor.onRequest` and log `err.message ?? err.type.name` in `onError`; fix the `_prefix` wording in `docs/logging_policy.md`; restore `sanitizeQueryForLog` redaction and `LoggingInterceptor` truncation checks in release-hardening verification (`repo policy` / `audit finding`).
- Protect all concurrency races, single-emission/order-independent move filtering, and release-mode redaction/truncation contracts (`repo policy`).

**Acceptance criteria:**
- Overlapping `refreshCacheSize`/`clearCache`, `PokemonListCubit` remove+re-add/retry, `LoadCubit` double-retry, and `PokedexBloc`/`HomeBloc` overlapping fetches never emit stale state or throw on closed cubits.
- `DetailMovesCubit` emits once per filter change and returns identical results regardless of input move order.
- Release-mode logging redacts user team names and search queries, verbose headers truncate at `maxPayloadLength`, and release-hardening tests enforce redaction and truncation.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 4 — Domain Logic, Form Classification, and Sprite Gallery

**Starting points (candidates):** `lib/src/3_domain/helpers/pokemon_form_classifier.dart`, `pokemon_index_filter_helper.dart`, `index_suggestions_filter.dart`, `sprite_gallery_helper.dart`, `game_version_mappings.dart`, `text_normalizer.dart`, `team_summary_helper.dart`, `lib/src/3_domain/entities/pokemon_index_entry.dart`, `ability_detail.dart`, `pokemon_species.dart`, `sprite_variant.dart`, `lib/src/3_domain/value_objects/pokemon_name.dart`, `lib/src/3_domain/domain.dart`.

**Required behavior:**
- Classify `-mega-z` forms as `PokemonFormCategory.mega` (reusing `isMegaFormName`), format them as `'Mega <Parent> Z'`, and badge them `'MEGA Z'` (`audit finding`).
- Filter out entries failing `PokemonFormClassifier.hasRealForm(entry.name)` inside `enrichEntries` so vestigial `-mega` entries never appear in Pokédex browsing, Mega filter, or Home autocomplete (`repo policy` / `audit finding`).
- Preserve sub-form qualifiers in multi-variant regional and Gigantamax display names and compute battle-mode badges by stripping the canonical parent species prefix as specified in §4 (`audit finding`).
- Fix `PokemonFormClassifier._formatSuffixName` to strip the raw parent slug so punctuated species (`mr-mime`, `mime-jr`, `type-null`) do not duplicate their name (`audit finding`).
- Fix `resolveIntroductionGeneration` for Gen 7–9 Megas and cross-generation battle modes (`dialga-origin`, `palkia-origin`, `ursaluna-bloodmoon`, `greninja-ash`) and remove redundant no-op checks (`audit finding`).
- In `enrichEntries`, avoid adding `parentId` to `formsByParentId` when `parentId == entry.id`; add `_unset` sentinel support to `PokemonIndexEntry.copyWith` and align `props` vs `summary` parent fields (`audit finding`).
- Update `SpriteGalleryHelper.buildAllVariants` to use `pokemon.sprites.frontDefault` directly so `artworkDefault` is never duplicated as `frontDefault` and missing fields return `null` (`audit finding`).
- Make `PokemonName` extend `Equatable` with `props => [value]` (`repo policy`).
- Export `entities/learn_method.dart` from `lib/src/3_domain/domain.dart` and remove unused `lib/src/3_domain/entities/entities.dart` (`repo policy` / `audit finding`).
- Check `isNotEmpty` on fallback lookups in `AbilityDetail` and `PokemonSpecies` so empty strings never block non-empty or English fallbacks (`audit finding`).
- Update `PokemonIndexFilterHelper.matchesQuery` to support localized form-name search (`languageCode` parameter, matching Italian `'archeo'`/`'gigamax'` and localized display names), apply prefix matching on numeric and `#` IDs per §4, and avoid per-entry `entry.types.toSet()` allocations (`audit finding`).
- Wrap `GameVersionMappings.canonicalVersions` in `List.unmodifiable` with precomputed O(1) rank maps; make `SpriteVariant.isShiny` an exhaustive switch; precompile a single `\s+` regex in `TextNormalizer`; reuse `member.memberKey` and `Set` in `TeamSummaryHelper` (`audit finding`).
- Protect all form classification/naming/badge rules, vestigial filtering, sprite gallery `null`/non-duplication rules, `PokemonName` equality, non-empty fallbacks, numeric prefix matching, and `GameVersionMappings` ordering (`repo policy`).

**Acceptance criteria:**
- `absol-mega-z` classifies as `mega`, displays as `Mega Absol Z`, and badges as `MEGA Z`; vestigial `staraptor-mega` is excluded from enriched index entries and suggestions.
- Multi-variant examples from §4 (`tauros-paldea-combat-breed`, `darmanitan-galar-zen`, `urshifu-rapid-strike-gmax`, `ogerpon-wellspring-mask`, `urshifu-rapid-strike`, `oricorio-pom-pom`, `mr-mime-*`) match §4 formatting without duplication or collisions.
- `SpriteGalleryHelper.buildAllVariants` never duplicates `artworkDefault` into `frontDefault` and returns `null` URLs when all sprite fields are null.
- `PokemonName('  Pikachu ') == PokemonName('pikachu')` is `true`; searching `'25'` matches `25` and `250` but not `125`, while `'#004'` matches Charmander.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 5 — Detail Screen Core, Evolution Chain, and `flutter_spinkit` Removal

**Starting points (candidates):** `lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart`, `sprite_box_image.dart`, `lib/src/1_presentation/pages/detail/detail_page.dart`, `_app_bar.dart`, `_loading.dart`, `widgets/detail_header.dart`, `pubspec.yaml`.

**Required behavior:**
- In `EvolutionChainWidget`, resolve tapped evolution node routes with `PokemonFormClassifier.resolveParentSpeciesName(node.speciesId, fallback: node.speciesName)` so suffix-required species (`aegislash` -> `aegislash-shield`, `lycanroc`, `toxtricity`, `urshifu`, `palafin`, etc.) never 404 (`PokeAPI contract` / `audit finding`).
- Fix `EvolutionChainWidget` when `rootNode.evolvesTo.length > 1` so Stage 3 descendants (e.g. Wurmple -> Silcoon -> Beautifly / Cascoon -> Dustox; Applin -> Dipplin -> Hydrapple) render recursively instead of disappearing, and remove the unused `fromNode` parameter on `_EvolutionStepRow` (`audit finding`).
- Format evolution node species names with `context.translatePokemonName(...)` instead of `.capitalize()` so hyphenated names (`mr-mime`, `porygon-z`, `type-null`) display cleanly; key the evolution `BlocProvider` on `evolutionChainUrl`; eliminate duplicated screen-reader announcements (`audit finding`).
- Pass `artworkDefault` and `artworkShiny` from `PokemonFormDetails` to `DetailHeader` so shiny mode displays high-resolution shiny artwork (`audit finding`).
- Fix `DetailHeader` so the `#001` Pokédex number scales cleanly without vertical clipping at 2.0× text scale, and fix `SpriteBoxImage` to short-circuit `sprite.isEmpty` and scale its fallback error icon to the box size (`audit finding`).
- Prevent `DetailAppBar` from overflowing on 320 dp phones when `isStale: true` (keeping primary Favorite/Shiny actions accessible and overflowing secondary actions or moving the stale indicator cleanly), and prevent `_DetailTabBar` from clipping Italian `"Statistiche"` on narrow phones (`audit finding`).
- Add `persist: false` and a `context.mounted` guard on the form-failure `SnackBar` in `DetailPage` (`audit finding`).
- Replace `SpinKitPouringHourGlassRefined` in `DetailLoading` with Material 3 `CircularProgressIndicator`, remove `flutter_spinkit` from `pubspec.yaml`, and run `fvm flutter pub get` (`user decision`).
- Protect evolution suffix routing, multi-stage root branching, hyphenated species names, shiny artwork rendering, `DetailAppBar(isStale: true)` 320 dp layout, and `DetailPage` form-failure SnackBar behavior (`repo policy`).

**Acceptance criteria:**
- Tapping `aegislash` in an evolution chain pushes `aegislash-shield`; Wurmple and Applin chains display Beautifly, Dustox, and Hydrapple; `mr-mime` renders `"Mr. Mime"`.
- Toggling shiny in `DetailHeader` uses `artworkShiny` when present.
- `flutter_spinkit` is absent from `pubspec.yaml` and `pubspec.lock`.
- `DetailAppBar(isStale: true)`, `_DetailTabBar` (Italian), and `DetailHeader` render with zero overflow on 320 dp and 2.0× text scale.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 6 — Detail Tabs, Bottom Sheets, and Detail Widgets

**Starting points (candidates):** `lib/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart`, `tabs/detail_info_tab.dart`, `tabs/detail_stats_tab.dart`, `tabs/detail_moves_tab.dart`, `tabs/detail_items_games_tab.dart`, `lib/src/1_presentation/widgets/detail/ability_detail_bottom_sheet.dart`, `move_detail_bottom_sheet.dart`, `cry_play_button.dart`, `detail_game_version_selector.dart`, `sprite_gallery_widget.dart`, `alternate_forms_widget.dart`.

**Required behavior:**
- Update `FormSelectionBottomSheet` to read live `pokemon`, `forms`, `speciesName`, and `typeColor` from `BlocBuilder` state rather than stale `widget.*` snapshots, dismiss form errors via `ClearPokemonFormFailureEvent` cleanly without triggering failing offline fetches, remove the unused `textColor` parameter, and remove the duplicate `Semantics` wrapper around `SwitchListTile.adaptive` (`audit finding`).
- Replace rigid horizontal `Row`s with `Wrap`/`Flexible` in `FormSelectionBottomSheet` (error actions), `AbilityDetailBottomSheet` (title + Hidden badge), and `MoveDetailBottomSheet` (stat badges) so none overflow on 320 dp, Italian locale, or 2.0× text scale; normalize move effect text with `TextNormalizer.cleanPokeApiText` (`audit finding`).
- Wrap `DetailStatsTab`'s missing-stats fallback (`stats.length < 6`) inside `DetailTabScrollView` so it respects `SliverOverlapInjector` inside `NestedScrollView` (`audit finding`).
- Key `DetailInfoTab`'s species `BlocProvider` on `pokemon.speciesUrl` and pass the localized Pokémon display name (not raw `pokemon.name`) to `CryPlayButton` (`audit finding`).
- Disable `CryPlayButton` (`onTap: null`, `Semantics.enabled: false`) when `cryUrl.isEmpty` or `mode == CryButtonMode.loading` (`audit finding`).
- Remove `isDense: true` on `DetailGameVersionSelector` to keep a 48 dp touch target and associate the `"Game Version"` label for screen readers (`audit finding`).
- In `DetailItemsGamesTab`, show `noData` when `_GameIndicesSection` is empty (Gen 6–9 and alternate forms), build encounter cards lazily with `SliverList.builder`, and keep `_GameIndicesSection` outside version-selection rebuilds (`audit finding`).
- Narrow `BlocBuilder<DetailMovesCubit, DetailMovesState>` in `DetailMovesTab` so the scroll container, version selector, and search field do not rebuild unnecessarily (`audit finding`).
- Use `Theme.of(dialogContext)` inside `SpriteGalleryWidget`'s `showDialog` builder, and eliminate duplicated screen-reader announcements in `AlternateFormsWidget` (`audit finding`).
- Protect bottom-sheet 2.0×/Italian overflow safety, `FormSelectionBottomSheet` multi-switch rollback, `DetailStatsTab`, `DetailItemsGamesTab`, and `CryPlayButton` empty-URL disabled state (`repo policy`).

**Acceptance criteria:**
- `FormSelectionBottomSheet` (with `formFailure != null`), `AbilityDetailBottomSheet` (`isHidden: true`), and `MoveDetailBottomSheet` render with zero overflow at 320 dp in Italian and at 2.0× text scale.
- Switching Form A -> Form B -> Form C (fails) inside `FormSelectionBottomSheet` and dismissing/rolling back clears the failure cleanly without refetching Form A.
- `CryPlayButton` with an empty URL does not invoke `controller.toggle('')`.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 7 — Core UI Lifecycles, Layouts, Routing, and Accessibility

**Starting points (candidates):** `lib/src/1_presentation/helpers/comparison_toggle.dart`, `lib/src/1_presentation/pages/teams/add_to_team_sheet.dart`, `team_summary_section.dart`, `team_detail_page.dart`, `teams_list_page.dart`, `lib/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart`, `lib/src/1_presentation/widgets/pokedex/pokedex_filter_bottom_sheet.dart`, `pokemon_card.dart`, `lib/src/1_presentation/pages/comparison/comparison_page.dart`, `widgets/comparison_stats.dart`, `lib/src/1_presentation/pages/home/_drawer.dart`, `_bloc.dart`, `home_page.dart`, `lib/src/1_presentation/widgets/home/recent_history_shelf.dart`, `lib/src/1_presentation/router/app_router.dart`, `lib/src/1_presentation/pages/settings/settings_page.dart`, `route_error/route_error_page.dart`, `startup_error/startup_error_page.dart`.

**Required behavior:**
- Fix action `SnackBar`s in `comparison_toggle.dart` and `add_to_team_sheet.dart`: set `persist: false` and capture `GoRouter.of(context)` before `showSnackBar` so tapping "View" never crashes or silently fails after the source card unmounts (`audit finding`).
- Call `FocusManager.instance.primaryFocus?.unfocus()` before navigation pushes from `HomeDrawer`, `PokemonCard`, and `PokedexBrowsePage` (and before opening `PokedexFilterBottomSheet`) (`repo policy` / `audit finding`).
- Fix `PokedexBrowsePage`: sync `_searchController` from bloc state only on external clears (never overwriting active user typing during 250 ms debounce), set `AlwaysScrollableScrollPhysics()` on `CustomScrollView` for pull-to-refresh on short lists, and show loading feedback inside `PokedexFilterBottomSheet` while type IDs fetch (`audit finding`).
- Fix `ComparisonPage` and Teams UI: lay out `ComparisonPage._SlotHeader` so Pokémon names get full column width above/below actions rather than ~50 dp; show `entry.isAlternateForm ? entry.dexNumberDisplay : entry.formattedId` on `ComparisonPage` and `TeamDetailPage`; render localized member names and typed failure messages in `TeamSummarySection` failure rows; guard `TeamSummarySection` `isLoading` with `widget.members.isNotEmpty` so empty teams show `noData` under Type coverage; add bottom list padding in `TeamsListPage` so the FAB never overlaps the last team card's menu (`audit finding`).
- Fix routing and utility pages: handle `?query=` updates when `/` is already mounted without recreating `HomeBloc` or losing its loaded index; add a `GoRouter` `redirect` normalizing two-slash `pokefinder://pokemon/<id>` URIs to `/pokemon/<id>`; add vertical spacing below dividers in `SettingsPage`; fix `RouteErrorPage` (`excludeFromSemantics: true` on illustration, `context.go(AppRoutes.home)` on "Go to Home", avoid fixed `Positioned` overlap on compact landscape, drop unused `rawParam`); pass `AppPalette.lightTheme`/`darkTheme` to `StartupErrorApp` and make `StartupErrorPage` scrollable (`audit finding`).
- Fix accessibility, contrast, and scaling in `RecentHistoryShelf`, `PokemonCard`, `TeamDetailPage`, and `ComparisonStats`: remove `shrinkWrap` tap-target reduction on recent search chips, allow shelf/chip heights to expand at 2.0× without clipping, mark decorative/redundant `Image.network` widgets `excludeFromSemantics: true`, use `onSurfaceVariant` instead of `outline` for small text, and add semantics/spacing to comparison stat bars (`audit finding`).
- Protect SnackBar auto-dismissal & post-unmount "View" taps, debounced search typing preservation, empty-team summary display, and two-slash deep-link routing (`repo policy`).

**Acceptance criteria:**
- Adding a Pokémon to comparison or a team shows a SnackBar with `persist: false` whose "View" button still navigates after the source card is scrolled away or unfavorited.
- Typing continuously in Pokédex Browse across debounce boundaries never drops characters.
- `pokefinder://pokemon/pikachu` and `pokefinder:///pokemon/pikachu` both resolve to Pikachu's detail route.
- Empty teams show `noData` under Type coverage, and failed team members display localized names + error messages.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 8 — Localization Fixes and ARB Cleanup

**Starting points (candidates):** `lib/l10n/app_en.arb`, `lib/l10n/app_it.arb`, `lib/l10n/translation_helper.dart`, `lib/l10n/locations_db.dart`, `lib/src/1_presentation/helpers/evolution_trigger_formatter.dart`, `lib/src/3_domain/helpers/string_casing_extensions.dart`, `test/widget/translation_coverage_test.dart`.

**Required behavior:**
- Add the `evolutionTriggerMoveType` ARB key (EN + IT, see §7) and use it in `EvolutionTriggerFormatter` for `knownMoveType` so Italian no longer renders hardcoded English `"move"` (`repo policy` / `audit finding`).
- Delegate `EvolutionTriggerFormatter._locationName` to `translateLocationSlug` (and `_moveName` to `translateMoveSlug`) so aliases like `mt-coronet` -> `Monte Corona` resolve consistently (`audit finding`).
- Fix `translateLocationSlug` to check exact `db` matches before stripping `-area` so `fight-area`, `resort-area`, and `survival-area` translate properly in Italian (`audit finding`).
- Fix `TranslationExtension.translateType` fallback from `.capitalize()` to `.toDisplayCase()`, and lowercase tail characters inside `StringCasingExtensions.toDisplayCase()` so uppercase unknown slugs (`'MYSTERY-ITEM'`) never render ALL-CAPS (`repo policy` / `audit finding`).
- Strip UTF-8 BOM (`\xef\xbb\xbf`) from `app_en.arb`, `app_it.arb`, and `locations_db.dart`; remove the 3 unused ARB keys (`rarity`, `genus`, `abilityDetail`) after confirming zero callers; apply the Italian copy corrections in §7; fix the orphaned doc comment and add `.toLowerCase().trim()` normalization in `translateGeneration` and `translateHabitat` (`audit finding`).
- Run `fvm flutter gen-l10n` and verify `untranslated_messages.txt` is `{}` (`repo policy`).
- Protect all slug translators (including `translateType`, `translateGameVersion`, `translateGeneration`, `translateHabitat`), uppercase unknown inputs, `fight-area`/`mt-coronet`, and EN/IT `knownMoveType` evolution triggers (`repo policy`).

**Acceptance criteria:**
- Both `app_en.arb` and `app_it.arb` start without UTF-8 BOM and parse as valid RFC 8259 JSON; `untranslated_messages.txt` is `{}`.
- `translateLocationSlug('fight-area', 'it') == 'Area Sfida'`, `EvolutionTriggerFormatter` formats `mt-coronet` in Italian as `"Monte Corona"` and `knownMoveType: 'fairy'` without English `"move"`, and `'MYSTERY-ITEM'.toDisplayCase() == 'Mystery Item'`.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 9 — Android, iOS, CI, and Scripts Hardening

**Starting points (candidates):** `android/app/build.gradle`, `android/build.gradle`, `android/gradle.properties`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`, `ios/Flutter/Debug.xcconfig`, `ios/Flutter/Release.xcconfig`, `ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`, `.github/workflows/ci.yml`, `scripts/coverage.sh`, `scripts/post_build.dart`, `scripts/generate_canonical_table.dart`, `scripts/sync-ai-docs.sh`, `scripts/verify.sh`, `.gitignore`.

**Required behavior:**
- Harden `android/app/build.gradle`: validate all four release signing values (`storeFile` existing on disk, `storePassword`, `keyAlias`, `keyPassword`), fail Gradle configuration fast if `prodRelease` lacks release signing, and keep debug-signing fallback strictly for `devRelease` (`audit finding`).
- Add `<queries>` for `https` (`ACTION_VIEW`) to `android/app/src/main/AndroidManifest.xml` for `url_launcher` on Android 11+, remove duplicate AGP classpath and deprecated `buildDir` in `android/build.gradle`, remove `android.enableJetifier=true` in `android/gradle.properties`, and remove the boilerplate `// TODO` in `android/app/build.gradle` (`audit finding`).
- Update iOS flavor config carefully without breaking `project.pbxproj` syntax: set `APP_DISPLAY_NAME` (`Pokefinder Dev` on `Debug-dev`, `Release-dev`, `Profile-dev`; `Pokefinder` on `Debug-prod`, `Release-prod`, `Profile-prod`), reference `$(APP_DISPLAY_NAME)` in `ios/Runner/Info.plist`, declare `CFBundleLocalizations` (`en`, `it`), and align Pods xcconfig includes and `Runner.xcscheme` prepare pre-action (`audit finding`).
- Update `.github/workflows/ci.yml` to add a `macos-latest` iOS `--no-codesign` build job scoped per §8 assumption (on `main` pushes and PRs touching `ios/**` or `pubspec.*`) (`audit finding`).
- Update `scripts/coverage.sh` to exclude generated files (`*.g.dart`, `app_localizations*.dart`, `bootstrap.config.dart`, `canonical_species_data.dart`), run `awk` under `LC_ALL=C`, reject non-numeric threshold arguments, and compare raw percentage before display rounding (`user decision` / `audit finding`).
- Harden `scripts/post_build.dart` (exact tag check via `git show-ref --tags --verify`, clean recovery guidance or rollback if `git push` fails), `scripts/generate_canonical_table.dart` (check HTTP 200 and close `HttpClient` in `try/finally`), `scripts/sync-ai-docs.sh` (exit non-zero on frontmatter name mismatch and align `bash scripts/sync-ai-docs.sh` header), align `scripts/verify.sh` format path with CI, and normalize `.gitignore` to LF (`audit finding`).
- Protect script behaviors (including `post_build.dart` tag/failure paths and `release_hardening_test.dart` platform checks) (`repo policy`).

**Acceptance criteria:**
- `bash scripts/coverage.sh 70` excludes generated files, passes under both `LC_ALL=C` and `LC_ALL=it_IT.UTF-8`, and rejects a non-numeric threshold argument with non-zero exit.
- `bash scripts/sync-ai-docs.sh` runs cleanly with zero unexpected drift; `.gitignore` uses LF endings.
- `android/app/build.gradle` fails fast on unsigned `prodRelease` while preserving `devRelease` CI builds; `Info.plist` uses `$(APP_DISPLAY_NAME)` and lists `en` + `it` localizations.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 10 — `MockPokemonRepository` Alignment and Test Suite Hygiene

**Starting points (candidates):** `lib/src/4_repository/repositories/mock_pokemon_repository.dart`, `test/helpers/pump_app.dart`, `test/helpers/in_memory_hydrated_storage.dart`, `test/integration/critical_journeys_test.dart`, `test/unit/`, `test/presentation/`, `test/bootstrap/`, `test/domain/evolution_chain_parser_test.dart`, `test/domain/game_version_mappings_test.dart`, `test/domain/stat_calculator_test.dart`, `test/application/`, `test/widget/`, `test/scripts/post_build_test.dart`, `test/release_hardening_test.dart`.

**Required behavior:**
- Align `MockPokemonRepository` with `PokemonRepositoryImpl`: validate `PokemonName`, look up requested Pokémon and abilities from mock data (including at least one alternate form), track mutable cache size across `clearCache()`, enrich mock index entries, populate form types/`/pokemon/` URLs and artwork URLs, and remove the stray U+00AD soft hyphen (`audit finding`).
- Fix integration Journey 7 in `critical_journeys_test.dart` so it resets DI (`configureDependencies`) while keeping the same `HydratedBloc.storage`, proving a fresh `LanguageCubit` hydrates from storage (`audit finding`).
- Reset `HydratedBloc.storage = InMemoryHydratedStorage()` in `pumpApp()` when creating default `TestAppCubits` so tests cannot leak persisted state across files, and replace duplicate local `_InMemoryStorage` classes with `test/helpers/in_memory_hydrated_storage.dart` (`repo policy` / `audit finding`).
- Replace slow `Future.delayed` sleeps and `warnIfMissed: false` in `critical_journeys_test.dart` with deterministic pumping, and add critical-journey coverage for rc2 flows (Pokédex browse/filter, Favorites, Teams, Comparison, Matchups, or `pokefinder://` deep link) (`audit finding`).
- Realign test directory placement with `docs/ai/skills/flutter-project-conventions.md`: move `test/unit/` files into `test/domain/` (and `pokemon_name_translation_test.dart` to `test/widget/`), move `test/presentation/` and `test/bootstrap/` tests to their documented folders, and move `test/domain/evolution_chain_parser_test.dart` to `test/repository/` (`repo policy`).
- Fix defective or brittle tests identified in the audit: `game_version_mappings_test.dart` (`versionsForGroup` call), `stat_calculator_test.dart` (hardcoded ground-truth numbers), `preferences_cubit_test.dart` (assert `clearCache()` boolean return & drop unused stubs), `pokemon_detail_bloc_test.dart` (assert base form reload count), `detail_game_version_cubit_test.dart` (include `heldItems`), `favorites_cubit_test.dart` (call `toggleFavorite`), `teams_cubit_test.dart` (realistic form ID >= 10001), `detail_preferences_test.dart` (restore `getIt` in `tearDown`), `detail_game_version_selector_test.dart` (close cubits), `post_build_test.dart` (`Platform.resolvedExecutable`), and `release_hardening_test.dart` (avoid brittle substring checks and assert deep-link schemes) (`audit finding`).

**Acceptance criteria:**
- `test/unit/` no longer exists; test directory structure matches `docs/ai/skills/flutter-project-conventions.md`.
- Journey 7 genuinely exercises `LanguageCubit.fromJson` on restart; `TestAppCubits` never leaks hydrated state between tests.
- `fvm flutter test` and `bash scripts/coverage.sh 70` pass cleanly and faster than baseline.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 11 — Strict Static Analysis (`analysis_options.yaml`)

**Starting points (candidates):** `analysis_options.yaml` and any files in `lib/`, `test/`, and `scripts/` flagged by the analyzer.

**Required behavior:**
- Enable strict analyzer language modes (`strict-casts: true`, `strict-inference: true`, `strict-raw-types: true`) and bug-catching linter rules (`unawaited_futures`, `cancel_subscriptions`, `close_sinks`, `avoid_dynamic_calls`) in `analysis_options.yaml` (`user decision`).
- Resolve every diagnostic reported by `fvm flutter analyze --fatal-infos` cleanly through proper types, explicit `unawaited(...)` / `await`, and proper disposal — without adding `// ignore` or `// ignore_for_file` suppressions in hand-written code (`user decision` / `repo policy`).
- Re-run `fvm dart format` on all touched files and confirm all tests stay green (`repo policy`).

**Acceptance criteria:**
- `analysis_options.yaml` contains the exact strict language modes and lint rules in §4.
- `fvm flutter analyze --fatal-infos` exits `0` with zero issues and zero new `// ignore` comments in hand-written `lib/` or `test/`.
- All checks in §5 pass, diff review completes cleanly, section 9 is updated, one local commit is created, and a brief Italian recap is posted.

---

### Checkpoint 12 — Dependency Bounds, Dead Code Cleanup, Final Polish, and Changelog

**Starting points (candidates):** `pubspec.yaml`, `lib/src/1_presentation/widgets/detail/bold_label_value.dart`, `lib/src/1_presentation/extensions/extensions.dart`, `lib/src/1_presentation/presentation.dart`, `lib/src/1_presentation/pages/home/home_page.dart`, `lib/src/1_presentation/widgets/home/poke_text_field.dart`, `recent_history_shelf.dart`, `lib/src/1_presentation/pages/favorites/favorites_page.dart`, `teams/team_detail_page.dart`, `teams/team_summary_section.dart`, `about/about_page.dart`, `lib/src/1_presentation/widgets/pokedex/pokedex_filter_bottom_sheet.dart`, `lib/src/4_repository/repositories/pokemon_repository_impl.dart`, `lib/bootstrap.dart`, `.vscode/settings.json`, `CHANGELOG.md`.

**Required behavior:**
- Tighten `pubspec.yaml` version bounds: replace `intl: any` with `^0.20.0` and update stale lower bounds (`build_runner`, `json_serializable`, `hive_ce`, `meta`), then run `fvm flutter pub get` (`audit finding`).
- Remove verified dead code (after confirming zero remaining callers): `bold_label_value.dart` (and its dead test), `extensions/extensions.dart`, unused `presentation.dart` exports (`about_page.dart`, `route_error_page.dart`), unused domain symbols (`TypeMatchupGroups.isEmpty`, `PokemonIndexEntry.customDisplayName`, `Language.description`, `EvolutionNode.speciesUrl`, `String.capitalizeWords()`, `PokemonTeam.canAdd`), no-op `ConstrainedBox(maxWidth: 500)` in `RecentHistoryShelf`, and stale `cSpell.words` (`usecase`, `usecases`) in `.vscode/settings.json` (`audit finding`).
- Consolidate shared UI components: reuse `TypeMatchupChart.battleTypes` in `PokedexFilterBottomSheet`; align `FavoritesPage` grid breakpoints and aspect ratio with `PokedexBrowsePage`; reuse `EmptyStateView`, `SurfaceCard`, `SectionTitle`, and `FailureRetryCard` where hand-rolled (`TeamDetailPage`, `AboutPage`, detail bottom sheets); remove redundant 48×48 `SizedBox` wrappers around Material 3 `IconButton`s in `TeamDetailPage` and `TeamSummarySection` (`audit finding`).
- Apply final performance and lifecycle polish: use `MediaQuery.sizeOf` / `MediaQuery.viewInsetsOf` in `PokeTextField` and `AddToTeamSheet`; avoid repeated O(N) scans per suggestion in `PokeTextField`; move `RecentHistoryShelf` outside `BlocBuilder<HomeBloc, HomeBlocState>`; add a 24 h TTL (with injected `Clock`) and concurrent catalog load in `PokemonRepositoryImpl`; register `@disposeMethod` / `dispose:` cleanup hooks for `getIt` singletons and regenerate `bootstrap.config.dart` if annotations change (`audit finding`).
- Add a concise, grouped `## [Unreleased]` entry in `CHANGELOG.md` summarizing the meaningful improvements without touching released sections (`repo policy`).
- Run the full repository verification suite (`fvm dart format --output=none --set-exit-if-changed .`, `bash scripts/verify.sh`, `bash scripts/coverage.sh 70`) (`repo policy`).

**Acceptance criteria:**
- `fvm dart format --output=none --set-exit-if-changed .`, `bash scripts/verify.sh`, and `bash scripts/coverage.sh 70` all pass with zero issues.
- `CHANGELOG.md` has a clean `## [Unreleased]` section reflecting the improvements.
- Diff review completes cleanly, section 9 is updated, one local commit is created, and the final Italian recap notes that the branch is ready for final verification and removal of `docs/improvements/` before squash-merging into `main`.

## 7. User-visible texts

| Key | Action | English (`app_en.arb`) | Italian (`app_it.arb`) | Source |
|---|---|---|---|---|
| `evolutionTriggerMoveType` | Add | `Knows a {type}-type move` | `Conosce una mossa di tipo {type}` | Audit finding / Repo policy |
| `teamNameHint` | Update IT | *(keep `E.g. Kanto starters`)* | `Es. Starter di Kanto` | Audit finding |
| `moveBadgeTutor` | Update IT | *(keep `Tutor`)* | `Esperto` | Audit finding |
| `moveBadgeLevel` | Update IT | *(keep existing EN)* | `Liv. {level}` | Audit finding |
| `defaultForm` | Update IT | *(keep `Default Form`)* | `Forma predefinita` | Audit finding |
| `gameLegendsArceus` | Update IT | *(keep existing EN)* | `Leggende Pokémon: Arceus` | Audit finding |
| `spriteTitle` | Update IT | *(keep existing EN)* | `Galleria degli sprite` | Audit finding |
| `formBadgeRegionalIndicator` | Update IT | *(keep `🌍 Regional`)* | `🌍 Regionale` | Audit finding |
| `rarity`, `genus`, `abilityDetail` | Remove | *(unused — verify zero callers before deleting)* | *(unused)* | Audit finding |

## 8. Open questions

1. **Android R8 shrinking (`minifyEnabled` + `shrinkResources`) in Checkpoint 9:** Enabling R8 reduces APK/AAB size, but native plugins (`just_audio`, `jni`, `url_launcher`, `package_info_plus`) should be smoke-tested with a real release build on a device/emulator to verify keep rules.
   - **Options:** (A) Skip R8 in Checkpoint 9 and enable it later during a device release smoke test; (B) Enable R8 in Checkpoint 9 with standard keep rules.
   - **Recommendation:** Option A.
   - **Assumption until answered:** Skip R8 shrinking in Checkpoint 9.
2. **GitHub Actions `macos-latest` iOS build job in Checkpoint 9:** Catches native iOS regressions automatically, but consumes macOS runner minutes on private repos (free on public repos).
   - **Options:** (A) Run on every PR and `main`; (B) Run on `main` pushes and PRs touching `ios/**` or `pubspec.*`; (C) Skip iOS CI build.
   - **Recommendation:** Option B (good coverage with minimal runner minutes).
   - **Assumption until answered:** Option B.
3. **`HiveLocalStorage` `Box<String>` vs `LazyBox<String>`:** Switching to `LazyBox<String>` saves ~15–30 MB of resident RAM when cache is full, but changes `getByteSize()` and unindexed pinned checks to async disk reads.
   - **Options:** (A) Keep `Box<String>` and focus on corruption recovery and LRU correctness; (B) Migrate to `LazyBox<String>`.
   - **Recommendation:** Option A.
   - **Assumption until answered:** Keep `Box<String>`.
4. **Splitting files over ~400 lines:** Four files (`pokemon_repository_impl.dart`, `pokemon_form_classifier.dart`, `evolution_chain_widget.dart`, `detail_info_tab.dart`) are between 406 and 537 lines.
   - **Options:** (A) Split only if a checkpoint grows a file further or exposes a natural seam; (B) Split all four proactively.
   - **Recommendation:** Option A.
   - **Assumption until answered:** Option A.

## 9. Progress log

### Session 0 — Plan created and refined (2026-12-06)

- **Start state:** Branch `feat/improvements` created from `main` (`602b5e6`); working tree contains `docs/improvements/audit_report.md` and `docs/improvements/plan.md`.
- **Completed:** Full repository audit verified (`720/720` tests passing, 87.7% total / 91.8% hand-written coverage), user decisions recorded, and 12 atomic checkpoints finalized for sequential execution with per-checkpoint local commits.
- **Next checkpoint:** Checkpoint 1 — Storage, Cache, Network, DTOs, and Startup Resilience.

### Checkpoint 1 — Storage, Cache, Network, DTOs, and Startup Resilience (2026-12-07)

- **Start state:** Branch `feat/improvements` at `602b5e6`; working tree clean except the untracked `docs/improvements/` planning files (included in this commit).
- **What was done:**
  - `HiveLocalStorage`: corrupt-box recovery (delete the corrupt box from disk, reset `_accessOrder`/`_pinnedKeys`, reopen a clean one) behind a single in-flight open so concurrent callers join the same recovery; `clear()`/`delete()` mutate the LRU trackers only after the box operation (no ghost keys); `_evictLru()` purges ghost keys, evicts in a `while` loop, and `write()` is serialized so `box.length` never exceeds `_maxEntries` under concurrent writes.
  - `PokeApiCache`: storage reads guarded with `try/catch` (a storage failure never aborts an online fetch nor masks a `forceRefresh` network error); `clear()` empties `_inFlight` so post-clear callers refetch; persistence moved into the shared request (once per request, not per joined caller); a `_persistedEpochs` map prevents a slow pre-clear write from deleting a newer post-clear entry; the post-clear `delete` is guarded and identity-checked.
  - `DioApiClient`: unwraps `DioExceptionType.unknown` — a wrapped `FormatException` is rethrown (→ `InvalidResponseFailure` downstream), a wrapped `SocketException` maps to `isConnectionError: true` (→ `NetworkUnavailableFailure` downstream).
  - DTOs: `RawPokemon.cries`/`Cries.latest`/`height`/`weight` accept `null` (repository defaults: `cry: ''`, `height`/`weight: 0.0`); dropped unused required fields `RawGameIndex.gameIndex`, `StatContainer.effort`, `Stat.url`; `*.g.dart` regenerated.
  - `PokemonRepositoryImpl`: `getMoveDetail` normalizes flavor text with `TextNormalizer.cleanPokeApiText`; `_toFailure` maps `FileSystemException` to `StorageFailure`.
  - `bootstrap()`: re-entry guard for repeated Retry taps; startup errors logged with stack traces in debug mode (get_it logger when registered, standalone `EnLogger` fallback otherwise).
  - `configureDependencies`: registers a `Bloc.observer` forwarding `onError` to `EnLogger` (HydratedBloc persistence errors are no longer silently dropped).
  - `initializeMobileStorage`: closes the previous `HydratedStorage` before rebuilding, so a retry after a partial startup failure cannot collide with the box the old instance holds.
  - 23 new tests covering every fixed behavior (corrupt-box recovery incl. concurrent opens, ghost-key LRU cap, concurrent-write cap, storage-read fallback/masking, persist-once, `_inFlight` clearing, slow pre-clear delete, Dio unknown-wrapping ×2, nullable DTO parsing, move-text normalization, `FileSystemException` mapping, `getAbilityDetail` mapping/error coverage, bootstrap re-entry, startup-error logging, observer error forwarding, storage re-initialization).
- **Changed files:**
  - `lib/`: `main.dart`, `bootstrap.dart`, `bootstrap/mobile_storage_initializer.dart`, `src/4_repository/datasources/implementations/{hive_local_storage,poke_api_cache,dio_api_client}.dart`, `src/4_repository/repositories/pokemon_repository_impl.dart`, `src/4_repository/models/raw_pokemon/**` (5 DTOs + 5 regenerated `*.g.dart`).
  - `test/`: `repository/{hive_local_storage,poke_api_cache,dio_api_client,pokemon_repository_impl}_test.dart`, `widget/bootstrap_test.dart`, `bootstrap/mobile_storage_initializer_test.dart`.
- **Verification output:** `fvm dart format` on all 18 touched files (generated files unchanged by codegen); `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 743/743 passed (720 baseline + 23 new); `bash scripts/coverage.sh 70` → 88.4% total line coverage; `bash scripts/verify.sh` → all checks passed; `fvm flutter gen-l10n` → `untranslated_messages.txt` is `{}`; `fvm dart run build_runner build` → only the five expected `*.g.dart` files changed, `bootstrap.config.dart` untouched.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major findings, 4 Minor. Fixed: M1 (concurrent box-open during corrupt recovery could strand a write — single in-flight `_openingBox` guard + concurrent-recovery regression test), M3 (`delete before first open` test had no regression leverage — strengthened with cap-filling writes), M4 (the new `Bloc.observer` had no test — end-to-end test drives a HydratedBloc write failure through `configureDependencies` and asserts the logged message). Kept as-is: M2 (the storage re-initialization test cannot fail on POSIX without the fix because the colliding `hydrated_box.lock` semantics are Windows-specific; the fix itself is correct and the test still documents the contract, per the reviewer's accepted option).
- **Deviations from plan:** None.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Harden storage, cache, network and startup resilience" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 2 — Audio Playback Reliability and Hydrated Persistence Safety (2026-12-07)

- **Start state:** Branch `feat/improvements` at `ef66bc7`; working tree clean.
- **What was done:**
  - `JustAudioCryController`: subscribes to `_player.errorStream` (cancelled in `dispose()`) and marks the cry `unavailable` + `loading: false` immediately for runtime and iOS `just_audio_media_kit` failures; `playerStateStream` and `playbackEventStream` errors share the same handler.
  - `play()`'s replay fast path now requires `!_loading` and `processingState != idle`, so a second `play(sameUrl)` during a load can no longer wedge `loading: true`; `toggle()`'s stop branch also clears `loading`.
  - All `play()`, `seek()`, `stop()` and `setVolume()` calls are guarded: failures are logged and mark the cry unavailable instead of escaping as unhandled async errors; `_load()` calls `stop()` on timeout and ignores any stop error.
  - `FavoritesCubit`, `RecentHistoryCubit`, `PreferencesCubit`, `LanguageCubit`, `FavoritePokemon`, `RecentPokemon`: every `as T?` cast replaced with runtime `is` checks, so one malformed field can never throw `TypeError` and trigger a HydratedBloc storage wipe.
  - `cryVolume` rejects `NaN`/infinity in both `setCryVolume` and `fromJson` (persisted value falls back to `1.0`); hydrated history caps `recentPokemon` to `kMaxRecentPokemon` and trims, filters and caps `recentSearches` to `kMaxRecentSearches`.
  - `PokemonSummary.fromJson` rejects `parentSpeciesId <= 0`, trims `parentSpeciesName` and normalizes blanks to `null`; `PokemonTeam.fromJson` accepts only scalar string/numeric ids and rejects maps, lists and booleans.
  - 17 new tests: errorStream/loading state, playback-stream fallback, concurrent `play(sameUrl)`, timeout stop, player-method exceptions, subscription disposal, wrong-typed and capped JSON hydration for every affected cubit/entity, finite volume, non-positive parent ids, wrong-typed nested summary fields and scalar team ids.
- **Changed files:**
  - `lib/`: `src/4_repository/services/cry_audio_controller_impl.dart`, `src/2_application/bloc/{favorites,recent_history,preferences,language}_cubit/*.dart`, `src/3_domain/entities/{favorite_pokemon,recent_pokemon,pokemon_summary,pokemon_team}.dart`.
  - `test/`: `repository/cry_audio_controller_impl_test.dart`, `application/{favorites,recent_history,preferences,language}_cubit_test.dart`, `domain/{favorite_and_recent_entities,pokemon_team}_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all 16 touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 760/760 passed (743 baseline + 17 new); `bash scripts/coverage.sh 70` → 88.3% total line coverage. No ARB or codegen changes, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major findings, 7 Minor. Fixed: M1 (unguarded `playerStateStream` error → shared handler), M2 (`toggle()` stop branch could leave `loading: true` → clears it and emits), M4 (restored a `playbackEventStream` error test), M5 (dispose test now proves `_errorSubscription` cancellation), M6 (recent-search cap test asserts the exact retained list), M7 (added wrong-typed nested `PokemonSummary` fields test). Kept as-is: M3 (a late player error carries no source identity, so it can mark a newer load unavailable; there is no cheap correct generation scoping and the UI disables taps while loading — accepted race, recorded here).
- **Deviations from plan:** None. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Harden cry playback and persisted state parsing" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 3 — Application Concurrency, State Hygiene, and Logging Privacy (2026-12-07)

- **Start state:** Branch `feat/improvements` at `f446e28`; working tree clean.
- **What was done:**
  - `PreferencesCubit`: shared generation counter invalidates a slow `refreshCacheSize()` after a successful `clearCache()`, so the stale byte count cannot overwrite `0`; `isClosed` guards after every `await`.
  - `PokemonListCubit`: per-name request tokens drop stale retry/remove+re-add completions; `_setAll()` returns early when the name is no longer listed, avoiding spurious emissions.
  - `LoadCubit`: entry `isClosed` check plus a generation counter so overlapping retries cannot replace a newer success with a stale failure.
  - `PokedexBloc` and `HomeBloc`: index handlers registered with `restartable()` and guarded with `if (emit.isDone) return;` after `await`.
  - `PokemonFormDetailsCubit`: `isClosed` entry guard and per-call/state deduplication, so loaded or repeated forms are requested once.
  - `PokemonDetailSuccess.encounters` and `DetailMovesState.selectedVersionGroup` now support the `_unset` sentinel; `PokemonDetailSuccess.summary` drops redundant fallbacks.
  - `DetailMovesCubit` combines filter update and filtering into one emit per interaction; duplicate moves at level 0 use learn-method rank for an input-order-independent choice.
  - `PokemonDetailBloc` event handlers made private; `PokemonDetailEvent` converted to a sealed `Equatable` hierarchy.
  - Logging privacy: `TeamsCubit` team names and `PokedexBloc` queries pass through `sanitizeQueryForLog`, `LoggingInterceptor` truncates verbose headers and logs `err.message ?? err.type.name`; `docs/logging_policy.md` prefix wording corrected.
  - Import narrowing: five pure cubits use `package:bloc/bloc.dart`; `LanguageCubit` uses `dart:ui`.
  - 22 tests cover the new races, single-emission/order-independent move filtering, sentinels, call-site sanitizer wiring and header/error truncation.
- **Changed files:**
  - `lib/`: `src/2_application/bloc/{preferences,pokemon_list,load}_cubit/*.dart`, `src/2_application/bloc/{pokedex,home}_bloc/*.dart`, `src/2_application/bloc/pokemon_form_details_cubit/*.dart`, `src/2_application/bloc/detail_bloc/{detail_bloc,detail_event,detail_moves_cubit,detail_state}.dart`, `src/2_application/bloc/{teams,comparison,detail_game_version,language}_cubit/*.dart`, `src/4_repository/interceptors/logging_interceptor.dart`.
  - `test/`: `application/{preferences_cubit,pokemon_list_cubit,load_cubit,pokedex_bloc,home_bloc,pokemon_form_details_cubit,detail_moves_cubit,detail_state}_test.dart`, `release_hardening_test.dart`.
  - `docs/`: `logging_policy.md`, `improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all 24 touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 782/782 passed (760 baseline + 22 new); `bash scripts/coverage.sh 70` → 88.5% total line coverage. No ARB or codegen changes, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major findings, 3 Minor test gaps and 2 optional nits. Fixed: removed the non-discriminating Pokedex close test, added the `PokemonListCubit` remove+re-add race test, added the repeated-form intra-call test, added a release-hardening guard that the sanitizer is wired at the `TeamsCubit`/`PokedexBloc` call sites, and moved the `PreferencesCubit` generation bump into the successful-clear branch so a failed clear no longer discards an in-flight refresh.
- **Deviations from plan:** None. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Harden application concurrency, state hygiene and log privacy" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 4 — Domain Logic, Form Classification, and Sprite Gallery (2026-12-07)

- **Start state:** Branch `feat/improvements` at `56c8ad8`; working tree clean.
- **What was done:**
  - `-mega-z` forms now classify as `PokemonFormCategory.mega` through `isMegaFormName`, format as `Mega <Parent> Z` and badge as `MEGA Z`.
  - `enrichEntries` drops entries failing `hasRealForm`, so vestigial `-mega` entries never reach Pokédex browsing, the Mega filter or Home suggestions; a form whose resolved parent is its own id no longer makes that entry advertise itself as an alternate form.
  - Multi-variant names keep their qualifier: the regional marker suffix (`Paldean Tauros (Combat Breed)`, `Darmanitan di Galar (Zen)`) and the G-Max suffix (`Gigantamax Urshifu (Rapid Strike)`, `Urshifu Gigamax (Rapid Strike)`) in both languages; battle badges strip the canonical species prefix (`WELLSPRING MASK`, `RAPID STRIKE`, `POM POM`, `LOW KEY`).
  - `resolveSpeciesSlugPrefix` derives the plain species slug from a form name, because the id-based parent name can be a default-form slug (`darmanitan-standard`, `urshifu-single-strike`); `_formatSuffixName` strips the raw slug, so `mr-mime`, `mime-jr` and `type-null` no longer duplicate their name.
  - `resolveIntroductionGeneration` attributes post-Generation 6 Megas (curated `kLaterGenerationMegaSpecies` plus every `-mega-z`) to Generation 9, the cross-generation battle modes (`dialga-origin`/`palkia-origin` 8, `greninja-ash` 7, `ursaluna-bloodmoon` 9) correctly, and keeps Zygarde 10%/Complete/Power Construct at 7 while the base 50% stays on the parent generation; the redundant no-op checks were removed.
  - `PokemonIndexEntry.copyWith` supports the `_unset` sentinel for nullable fields and `props` now uses the raw parent fields, matching the lineage carried by `summary`.
  - `SpriteGalleryHelper.buildAllVariants` reads `sprites.frontDefault` directly, so artwork is never duplicated as "Front" and missing fields stay `null`.
  - `PokemonName` extends `Equatable`; `entities/learn_method.dart` is exported from `domain.dart` and the unused `entities/entities.dart` was deleted.
  - `AbilityDetail` and `PokemonSpecies` skip empty strings when resolving localized and English fallbacks.
  - `PokemonIndexFilterHelper.matchesQuery` takes `languageCode`, matches localized display names and Italian keywords (`archeo`, `gigamax`, `regionali`), applies prefix matching on raw and parent ids with an optional `#` and zero padding (`25` matches 25/250 but not 125/1025; `#004` and `004` match 4), and no longer allocates a type `Set` per entry. `filterAndSort` and `filterIndexSuggestions` forward the parameter and `PokeTextField` passes the active locale.
  - `GameVersionMappings.canonicalVersions` is unmodifiable with precomputed O(1) version and group ranks; `SpriteVariant.isShiny` is an exhaustive switch; `TextNormalizer` compiles one `\s+` regex; `TeamSummaryHelper` reuses `memberKey` and `Set`.
  - 22 new tests cover mega-z, vestigial filtering, multi-variant names and badges, punctuated slugs, generation attribution, the sentinel and equality alignment, sprite `null` rules, empty fallbacks, localized/numeric search, version ordering, the shiny switch and `PokemonName` equality.
- **Changed files:**
  - `lib/`: `src/3_domain/domain.dart`, `src/3_domain/entities/{ability_detail,pokemon_index_entry,pokemon_species,sprite_variant}.dart`, `src/3_domain/entities/entities.dart` (deleted), `src/3_domain/helpers/{game_version_mappings,index_suggestions_filter,mega_evolution_data,pokemon_form_classifier,pokemon_index_filter_helper,sprite_gallery_helper,team_summary_helper,text_normalizer}.dart`, `src/3_domain/value_objects/pokemon_name.dart`, `src/1_presentation/widgets/home/poke_text_field.dart`.
  - `test/`: `unit/{pokemon_form_classifier,pokemon_index_entry,pokemon_index_filter_helper,index_suggestions_filter}_test.dart`, `domain/{game_version_mappings,pokemon_name,species_and_ability,sprite_gallery_helper}_test.dart`, `presentation/sprite_gallery_widget_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 804/804 passed (782 baseline + 22 new); `bash scripts/coverage.sh 70` → 88.8% total line coverage. No ARB or annotated classes changed, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major findings, 3 Minor and several nits. Fixed: unified the `#`/zero-padding numeric contract and added `004`/`#0004` coverage; removed the unrequested any-language genus fallback; corrected the Zygarde rule and comment; added the `kLaterGenerationMegaSpecies` subset invariant test; tightened the localized-search assertions and added a vestigial-entry suggestion test; deduplicated display-name work and made `rawParent` lazy; replaced brittle first/last version assertions. Kept as-is: `PokedexBloc` still calls `filterAndSort` with the default `languageCode: 'en'` because it has no locale dependency; Home autocomplete passes the active locale, and threading the locale into the Pokédex screen is left to a later UI checkpoint.
- **Deviations from plan:** No per-form generation data exists, so "Gen 7–9 Megas" is implemented as a curated post-Generation 6 species set mapped to Generation 9 (Legends: Z-A / Mega Dimension). Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Fix domain form classification, search and sprite gallery" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 5 — Detail Screen Core, Evolution Chain, and `flutter_spinkit` Removal (2026-12-07)

- **Start state:** Branch `feat/improvements` at `ee215a6`; working tree clean.
- **What was done:**
  - `EvolutionChainWidget`: tapped nodes route to `PokemonFormClassifier.resolveParentSpeciesName(node.speciesId, fallback: node.speciesName)`, so `aegislash` opens `aegislash-shield` (and the other suffix-required species) instead of 404ing.
  - Root-branched chains render every branch through the recursive `_buildChainRow`, so Stage 3 descendants (Wurmple -> Beautifly/Dustox, Applin -> Hydrapple) are no longer dropped; each branch keeps its `SurfaceCard` and a horizontal scroll. The obsolete `_EvolutionStepRow` (and its `fromNode`) was removed.
  - Evolution node names go through `context.translatePokemonName`, rendering `Mr. Mime`, `Mime Jr.`, `Porygon-Z` and `Type: Null` cleanly; the `BlocProvider` is keyed on `evolutionChainUrl`; `excludeSemantics` plus an explicit `onTap` removes the duplicated announcement without losing the screen-reader tap action.
  - `DetailPage` passes `artworkDefault`/`artworkShiny` to `DetailHeader`, so shiny mode keeps the 475 px official artwork. `DetailHeader` now uses an `AnimatedSwitcher`, not `AnimatedCrossFade`, so only the visible artwork is requested (no download of the shiny image before the first toggle).
  - `DetailHeader`'s name row is a `ConstrainedBox(minHeight: 44)` under a `Column` with an `Expanded` sprite area, so `#001` grows at 2.0x text scale instead of being clipped by a fixed 44 dp row.
  - `SpriteBoxImage` short-circuits `sprite.isEmpty` (no `Image.network('')`) and scales its fallback icon with the box (`size * 0.34`, capped at 48).
  - `DetailAppBar` moves Share/Compare/Team into a localized `PopupMenuButton` when the width is `<= 360 dp`, keeping Shiny, Favorite and the stale indicator in the toolbar, so `isStale: true` fits at 320 dp and 2.0x text scale.
  - `_DetailTabBar` uses a 4 dp label padding so Italian "Statistiche" fits the 320 dp bar.
  - The form-failure `SnackBar` sets `persist: false` and its Retry action guards `context.mounted` before reading the bloc.
  - Replaced `SpinKitPouringHourGlassRefined` with Material 3 `CircularProgressIndicator`; `flutter_spinkit` was removed from `pubspec.yaml`/`pubspec.lock` and `fvm flutter pub get` was run.
  - 12 new tests: suffix routing, Wurmple/Applin Stage 3 recursion, official display names + exact semantics label/tap action, provider reload on URL change, artwork default/shiny, name row growth at 2.0x, `DetailAppBar` at 320 dp/2.0x with a real leading `BackButton` and overflow menu items, `SpriteBoxImage` empty-URL and icon scaling, Italian tab padding, SnackBar `persist: false`, and Retry after the detail page is popped.
- **Changed files:**
  - `lib/`: `src/1_presentation/pages/detail/{_app_bar,_loading,detail_page}.dart`, `src/1_presentation/pages/detail/widgets/detail_header.dart`, `src/1_presentation/widgets/detail/{evolution_chain_widget,sprite_box_image}.dart`.
  - `pubspec.yaml`, `pubspec.lock` (`flutter_spinkit` removed).
  - `test/`: `widget/{evolution_chain_widget,detail_header,detail_widgets,detail_preferences,responsive_detail_page,comparison_page,sprite_box_image}_test.dart`, `integration/critical_journeys_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 816/816 passed (804 baseline + 12 new); `bash scripts/coverage.sh 70` → 89.4% total line coverage; `bash scripts/verify.sh` → all checks passed; `fvm flutter pub get` after the dependency removal. No ARB or annotated class changed, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context review: no Blocker/Major, 5 Minor. Fixed: M2 (`DetailHeader` mounted both artwork images and downloaded shiny on every open → `AnimatedSwitcher` with the selected asset only), M3 (compact breakpoint excluded exactly 360 dp → `<= 360`), M4 (app bar test lacked the real leading `BackButton` → pushed route under `GoRouter` and asserted it), M5 (duplicate-announcement test used `contains` → exact labels; added the `ValueKey(evolutionChainUrl)` reload test; added a `SpriteBoxImage` icon-scaling test). Kept: M1 (`spriteDefault`/`spriteShiny` names stay, since `SpriteBoxImage` is the generic artwork box and renaming is churn). The Italian tab-test asserts the tight label padding structurally because widget tests use the Ahem font, which cannot measure the real "Statistiche" width.
- **Deviations from plan:** `_EvolutionStepRow` was deleted outright rather than only losing its `fromNode` parameter, because the recursive `_buildChainRow` now renders every branch row. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Fix detail screen, evolution chain and drop flutter_spinkit" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 6 — Detail Tabs, Bottom Sheets, and Detail Widgets (2026-12-07)

- **Start state:** Branch `feat/improvements` at `cc1c1af`; working tree clean.
- **What was done:**
  - `FormSelectionBottomSheet` reads live `pokemon`, `forms`, `speciesName` and type color from the `PokemonDetailBloc` state, so the selected row, accent color and list follow in-sheet switches; removed the `pokemon`, `typeColor` and `textColor` parameters and the duplicate `Semantics` wrapper around `SwitchListTile.adaptive`.
  - Form-failure actions moved into a `Wrap`. Retry re-attempts the failed form; the dismiss action dispatches `ClearPokemonFormFailureEvent` and keeps the already loaded form, so an offline failure never triggers another request for the default form. The action now uses the existing `cancel` label (EN "Cancel" / IT "Annulla") because it dismisses the failure; `defaultFormRollback` becomes unused and is left for Checkpoint 8 ARB cleanup.
  - Form rows set `excludeSemantics: true` with an explicit `onTap`, so each form name is announced once and keeps its tap action.
  - `AbilityDetailBottomSheet` (title + Hidden badge) and `MoveDetailBottomSheet` (five stat badges) replace rigid `Row`s with `Wrap`; the move effect is normalized with `TextNormalizer.cleanPokeApiText`.
  - `DetailStatsTab` renders the missing-stats fallback inside `DetailTabScrollView` (`SliverFillRemaining`, `hasScrollBody: false`), keeping both the overlap injector and vertical centering.
  - `DetailInfoTab` keys the species `BlocProvider` on `pokemon.speciesUrl` and passes the localized Pokémon display name to `CryPlayButton`.
  - `CryPlayButton` is disabled (`onTap: null`, `Semantics.enabled: false`) when the URL is empty or playback is loading, so it never calls `toggle('')`.
  - `DetailGameVersionSelector` drops `isDense: true` to restore the 48 dp target and wraps its row in `MergeSemantics`, so the label and the selected version are announced together.
  - `DetailItemsGamesTab` builds encounter cards with `SliverList.builder`, keeps `_GameIndicesSection` outside version-selection rebuilds, and shows `noData` when there are no game indices.
  - `DetailMovesTab` narrows the moves `BlocBuilder`s to the method chips and the filtered list, so the scroll view, version selector and search field do not rebuild on moves-state changes.
  - `SpriteGalleryWidget` reads `Theme.of(dialogContext)` inside the preview dialog; `AlternateFormsWidget` uses `excludeSemantics` plus an explicit `onTap`, so each form is announced once.
  - 13 new tests: live form state and multi-switch dismiss without refetch, Italian 2.0x overflow for the three bottom sheets, move-effect normalization, stats fallback inside the scroll view, species reload on URL change, empty-URL cry disabling and volume ordering, 48 dp selector with merged semantics, no-data and lazy encounter cards, search focus preservation across filters, and a single alternate-form announcement.
- **Changed files:**
  - `lib/`: `src/1_presentation/pages/detail/{detail_page, tabs/detail_info_tab, tabs/detail_items_games_tab, tabs/detail_moves_tab, tabs/detail_stats_tab, widgets/form_selection_bottom_sheet}.dart`, `src/1_presentation/widgets/detail/{ability_detail_bottom_sheet, alternate_forms_widget, cry_play_button, detail_game_version_selector, move_detail_bottom_sheet, sprite_gallery_widget}.dart`.
  - `test/`: `fixtures/pokemon_fixture.dart`, `widget/{ability_detail_bottom_sheet, cry_play_button, detail_game_version_selector, detail_info_tab, detail_items_games_tab, detail_moves_tab, detail_preferences, detail_stats_tab, form_selection_bottom_sheet, move_detail_bottom_sheet, responsive_detail_page}_test.dart`, `presentation/alternate_forms_widget_test.dart`, `integration/critical_journeys_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 829/829 passed (816 baseline + 13 new); `bash scripts/coverage.sh 70` → 89.9% total line coverage; `bash scripts/verify.sh` → all checks passed. No ARB or generated files changed, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review: no Blocker, 1 Major, 5 Minor, 2 Nits. Fixed: Major 1 (the dismiss action used the "Reset to default form" label → relabeled to the existing `cancel` key), the form-row duplicate announcement, the missing `AlternateFormsWidget` semantics test, the missing moves search-focus guard test, the stats fallback centering (`SliverFillRemaining`), and the brittle lazy-build bound (60 encounters, `lessThan(30)`). The 48 dp selector also shifted the info tab, so the two `detail_preferences_test` cry taps now call `ensureVisible` before tapping. Kept: the alternate-form card uses `button: !isSelected` to match the evolution-chain pattern; the shared `NestedScrollView` test scaffold was left to Checkpoint 10 test hygiene.
- **Deviations from plan:** The dismiss action is labeled "Cancel" / "Annulla" (existing `cancel` key) instead of "Reset to default form", because it clears the failure and keeps the loaded form; `defaultFormRollback` is now unused and should be removed during Checkpoint 8 ARB cleanup. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Fix detail tabs, bottom sheets and detail widgets" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 7 — Core UI Lifecycles, Layouts, Routing, and Accessibility (2026-12-07)

- **Start state:** Branch `feat/improvements` at `9ca83c4`; working tree clean.
- **What was done:**
  - Action SnackBars capture `GoRouter.maybeOf(context)` before `showSnackBar`, so the "View" action still navigates after the source card unmounts; both add-to-team action SnackBars now set `persist: false` and auto-dismiss.
  - `HomeDrawer`, `PokemonCard`, and `PokedexBrowsePage` (random, compare, filters) unfocus the active field before navigation or before opening the filter sheet.
  - Pokedex Browse only mirrors an external clear into the search field and never overwrites focused typing with a stale debounced query; the catalog scroll view uses `AlwaysScrollableScrollPhysics`; the filter sheet shows a progress bar while type IDs load.
  - Comparison slot headers give the dex number and name the full column width and move share/remove below them; comparison and team detail show `displayDexNumber` (parent species number for alternate forms). Team summary failure rows show localized names plus `failure.localizedMessage`, and empty teams render `noData`. Teams list bottom padding keeps the FAB clear of the last menu.
  - A `?query=` update on the mounted Home route reuses the same `HomeBloc` and mirrors the query into the field; the router redirect normalizes `pokefinder://pokemon/<id>`, `pokefinder:///pokemon/<id>`, and `//pokemon/<id>` without rewriting `https` paths. `SettingsPage` adds spacing below every divider; `RouteErrorPage` is scroll-safe, decorative-illustration-free for semantics, always goes home, and drops `rawParam`; `StartupErrorPage` is scrollable and `StartupErrorApp` uses the app themes.
  - Accessibility/scaling: decorative card/team images are excluded from semantics, small text uses `onSurfaceVariant`, recent-search chips keep their default touch target, the recent shelf scales card width/height and keeps the dex number on one line, `PokemonCard`'s type row grows with text scale, and comparison stat bars name the owner Pokémon and add a min/max gap.
  - `PokemonIndexEntry.displayDexNumber` centralizes the canonical/alternate number rule.
  - 17 new tests cover SnackBar `persist: false` and post-unmount View taps, focused typing vs stale query, short-list physics, filter-sheet loading, alternate-form numbers on both screens, localized + typed team failures, empty-team `noData`, comparison header at 320 dp/2.0x, recent shelf at 2.0x, home query reuse with index preservation, three deep-link forms and the https non-rewrite, StartupErrorApp theme, and RouteErrorPage compact landscape.
- **Changed files:**
  - `lib/`: `src/1_presentation/helpers/comparison_toggle.dart`, `src/1_presentation/pages/{comparison/comparison_page,comparison/widgets/comparison_stats,home/_bloc,home/_drawer,home/home_page,pokedex_browse/pokedex_browse_page,route_error/route_error_page,settings/settings_page,startup_error/startup_error_page,teams/add_to_team_sheet,teams/team_detail_page,teams/team_summary_section,teams/teams_list_page}.dart`, `src/1_presentation/router/app_router.dart`, `src/1_presentation/widgets/{home/recent_history_shelf,pokedex/pokedex_filter_bottom_sheet,pokedex/pokemon_card}.dart`, `src/3_domain/entities/pokemon_index_entry.dart`.
  - `test/`: `presentation/app_router_test.dart`, `widget/{action_snackbar,comparison_page,pokedex_browse_page,pokedex_filter_bottom_sheet,recent_history_shelf,route_error_page,startup_error_page,teams_page}_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 846/846 passed (829 baseline + 17 new); `bash scripts/coverage.sh 70` → 90.1% total line coverage; `bash scripts/verify.sh` → all checks passed. No ARB or annotated class changed, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review found 3 Major: (M1) the recent shelf still collapsed the sprite because the dex number wrapped, (M2) the comparison number row still squeezed the ID at 320 dp/2.0x, (M3) no test protected `SnackBar.persist`. Fixed all three: the shelf now measures `scale(14)/14`, scales card width and height, and keeps the number on one line (new 2.0x image-size test); the comparison ID/name sit above the action row (new 320 dp/2.0x test); both SnackBar tests assert `persist == false`. Also fixed the actionable Minors: team failure test scoped to `TeamSummarySection`, home query test asserts the index survives, `StartupErrorApp` theme test, scheme-relative deep links, unambiguous stat-bar owner labels, a centralized `displayDexNumber`, a semantics assertion, and an https non-rewrite test. A second review pass reported no remaining Blocker/Major.
- **Deviations from plan:** The Pokédex typing test drives the listener with a synthetic stale state instead of the real 250 ms debounce (the debounce itself is covered in `pokedex_bloc_test`); the pull-to-refresh test asserts the physics contract rather than dispatching a gesture. `RecentHistoryShelf` keeps its existing 4-digit `dexNumberDisplay` because the audit treats its numbering as already correct. `CHANGELOG.md` is deferred to Checkpoint 12 per §5. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Fix UI lifecycles, routing and accessibility" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 8 — Localization Fixes and ARB Cleanup (2026-12-07)

- **Start state:** Branch `feat/improvements` at `8a0655e`; working tree clean.
- **What was done:**
  - Added the `evolutionTriggerMoveType` ARB key (EN `Knows a {type}-type move`, IT `Conosce una mossa di tipo {type}`) and switched `EvolutionTriggerFormatter` to it, removing the hardcoded English `"move"` from the Italian template.
  - `EvolutionTriggerFormatter._locationName` and `_moveName` now delegate to `translateLocationSlug` / `translateMoveSlug`, so `mt-coronet` resolves to `Monte Corona` and route/floor aliases stay consistent with the rest of the UI.
  - `translateLocationSlug` checks exact database matches (with aliases) before stripping the ignored `-area` suffix, so `fight-area`, `resort-area` and `survival-area` render as `Area Sfida`, `Area Svago` and `Area Provviste`; route and floor expansion still works for `kanto-route-1-area`, `trophy-garden-area` and `mt-coronet-1f`.
  - `translateType` falls back to `toDisplayCase()` instead of `capitalize()`, and `toDisplayCase()` now lowercases the tail of each word, so unknown uppercase slugs become `Mystery Item` rather than `MYSTERY ITEM` or raw hyphenated text.
  - `translateGameVersion`, `translateGeneration`, `translateHabitat`, `_translate` and `translateLocationSlug` normalize with `.toLowerCase().trim()` for both lookup and fallback; the orphaned doc comment above `translateGeneration` was removed.
  - Stripped the UTF-8 BOM from `app_en.arb`, `app_it.arb` and `locations_db.dart`; removed the unused `rarity`, `genus` and `abilityDetail` keys (plus `defaultFormRollback`, left unused by Checkpoint 6); applied the §7 Italian copy corrections for `teamNameHint`, `moveBadgeTutor`, `moveBadgeLevel`, `defaultForm`, `gameLegendsArceus`, `spriteTitle` and `formBadgeRegionalIndicator`.
  - Regenerated `app_localizations*.dart` with `fvm flutter gen-l10n`; `untranslated_messages.txt` is `{}`.
  - 6 new tests plus two updated copy assertions: `toDisplayCase` uppercase tail, EN/IT known-move and move-type triggers, `mt-coronet` in Italian, area-suffixed locations, uppercase/whitespace lookup and fallback for every slug translator, BOM-free ARB/database files, and the Italian sprite/regional-badge labels.
- **Changed files:**
  - `lib/`: `l10n/{app_en.arb,app_it.arb,locations_db.dart,translation_helper.dart}` (plus regenerated `app_localizations*.dart`), `src/1_presentation/helpers/evolution_trigger_formatter.dart`, `src/3_domain/helpers/string_casing_extensions.dart`.
  - `test/`: `domain/string_casing_extensions_test.dart`, `presentation/helpers/evolution_trigger_formatter_test.dart`, `presentation/sprite_gallery_widget_test.dart`, `widget/{pokemon_card,translation_coverage,translation_helper}_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 852/852 passed (846 baseline + 6 new); `bash scripts/coverage.sh 70` → 90.4% total line coverage; `bash scripts/verify.sh` → all checks passed; `fvm flutter gen-l10n` → `untranslated_messages.txt` is `{}`; `fvm dart run build_runner build` → no generated diff.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major, 3 Minor, 4 Nits. Fixed: M1 (normalization now also applies to fallback text, not only lookup); M2 (added Italian uppercase known-slug assertions for location, ability and game version, so the lowercase-lookup regression is actually protected); M3 (BOM check now covers all four `*_db.dart` files and uses a range-safe prefix comparison). Kept: N1 (`_typeName` duplicates the tiny `translateTypeOrNull` fallback rather than adding a new indirection), N2 (`Knows a {type}-type move` is the §7-mandated copy), N3 (future `generation-x` handling is out of scope), N4 (moving the file-content test to a non-widget folder is deferred to Checkpoint 10 test hygiene).
- **Deviations from plan:** Removed the extra unused `defaultFormRollback` key, as Checkpoint 6 explicitly deferred it to this cleanup. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Fix localization fallbacks and clean up ARB files" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 9 — Android, iOS, CI, and Scripts Hardening (2026-12-07)

- **Start state:** Branch `feat/improvements` at `7adea02`; working tree clean.
- **What was done:**
  - Android release signing: `android/app/build.gradle` resolves `storeFile`, `storePassword`, `keyAlias` and `keyPassword` from `key.properties` or the environment, requires all four plus an existing keystore file, and throws `GradleException` at configuration time when a `prodRelease` assemble/bundle/install/package task (or the `assemble`/`bundle`/`build` aggregate) is requested without them. The prod flavor gets release signing only when it is complete; the dev flavor falls back to debug signing, so `assembleDevRelease` keeps working in CI. The boilerplate `// TODO` was removed.
  - `android/build.gradle` drops the duplicate AGP classpath (`settings.gradle` already declares 9.5.1) and migrates the deprecated `buildDir` to `layout.buildDirectory` using the Flutter 3.50 template layout; `gradle.properties` drops `android.enableJetifier`; the manifest declares the https `ACTION_VIEW` query needed by `url_launcher` on Android 11+.
  - iOS: six per-configuration xcconfigs (`Debug/Release/Profile-{dev,prod}.xcconfig`) include the matching `Pods-Runner.<config>.xcconfig`; each Runner target configuration points at its own file; `APP_DISPLAY_NAME` is `Pokefinder Dev` on the three dev configurations and `Pokefinder` on the three prod and three unflavored ones; `Info.plist` uses `$(APP_DISPLAY_NAME)` and declares `CFBundleLocalizations` (`en`, `it`); `knownRegions` gains `it`; `Runner.xcscheme` gains the Flutter prepare pre-action used by the dev/prod schemes.
  - CI: a new `macos-latest` job runs `flutter build ios --flavor dev --release --no-codesign`. The verify job always sets `run=true` on main pushes and compares `origin/<base>...HEAD` on PRs, triggering only for `ios/**`, `pubspec.(yaml|lock)`, `.fvmrc` or `.github/workflows/ci.yml`; checkout fetches full history for that diff.
  - `scripts/coverage.sh`: excludes generated files (`*.g.dart`, `app_localizations*.dart`, `bootstrap.config.dart`, `canonical_species_data.dart`), exports `LC_ALL=C`, rejects non-numeric thresholds before running the suite, compares the raw four-decimal percentage and prints that raw value on failure. An `LCOV_FILE` seam lets the script tests exercise the maths without running the suite.
  - `scripts/post_build.dart`: exact tag check with `git show-ref --tags --verify --quiet`; a `_GitFailure` type replaces immediate aborts so a failed tag push deletes the local tag and prints recovery guidance.
  - `scripts/generate_canonical_table.dart`: checks HTTP 200 and closes `HttpClient` in `finally`; `scripts/sync-ai-docs.sh` exits non-zero on a frontmatter name mismatch and uses `bash scripts/sync-ai-docs.sh` in its header; `scripts/verify.sh` formats `.` like CI; `.gitignore` is normalized to LF.
  - 19 tests: 5 `coverage.sh` behaviour tests (generated exclusion, exact threshold, raw-vs-rounded failure, non-numeric and missing `LCOV_FILE`), 6 `post_build.dart` tests (including push-failure rollback and success when only a similar tag exists), and release-hardening checks that parse every Runner build configuration in `project.pbxproj` to assert its xcconfig and display name, plus manifest, CI, script and `.gitignore` contracts.
- **Changed files:**
  - `android/`: `app/build.gradle`, `app/src/main/AndroidManifest.xml`, `build.gradle`, `gradle.properties`.
  - `ios/`: `Runner/Info.plist`, `Runner.xcodeproj/project.pbxproj`, `Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`, `Flutter/{Debug,Release,Profile}-{dev,prod}.xcconfig` (six new files).
  - `.github/workflows/ci.yml`, `.gitignore`, `docs/ai/context.md`.
  - `scripts/`: `coverage.sh`, `generate_canonical_table.dart`, `post_build.dart`, `sync-ai-docs.sh`, `verify.sh`.
  - `test/`: `release_hardening_test.dart`, `scripts/post_build_test.dart`, `scripts/coverage_script_test.dart` (new).
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format --output=none --set-exit-if-changed .` → 0 changed; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 871/871 passed (852 baseline + 19 new); `bash scripts/coverage.sh 70` → 93.5–93.6% (small coverage jitter between runs) under both `LC_ALL=C` and `LC_ALL=it_IT.UTF-8`; `bash scripts/verify.sh` → all checks passed; `bash scripts/sync-ai-docs.sh` → clean, no tracked drift. iOS: `xcodebuild -list` and `-showBuildSettings` resolve all nine configurations; `fvm flutter build ios --flavor dev --debug --no-codesign` and `--flavor prod` both built, and the built app plist reports `Pokefinder Dev` / `Pokefinder` with `["en","it"]`. Android Gradle scripts were syntax-checked with Groovy 4.0.33 from the pinned Gradle 9.9.1 distribution; no ARB or annotated class changed, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major, 6 Minor, 4 Nits. Fixed: M1 (the pbxproj test now parses each Runner build configuration and asserts its own xcconfig and display name instead of counting strings), M2 (behaviour tests for exclusion, threshold and raw rounding, backed by the `LCOV_FILE` seam), M3 (the failure message prints the raw percentage), M4 (bash-driven script tests skip on Windows), M5 (the CI change filter also matches the workflow file), N1 (the prodRelease task list is narrowed to the signing tasks and aggregates), N3 (docs mention `.fvmrc` and the CI workflow), N4 (comment says "release-signed"). Kept: N2 (`export LC_ALL=C` follows §4's locale-independent gate contract, so the whole script stays locale-independent, not only awk), and M6's unexpected-`show-ref`-failure test (`git show-ref --quiet` reports a missing and an invalid ref with the same exit code, so that branch is unreachable from a valid repository; the similar-tag success test documents exactness).
- **Deviations from plan:** The Android Gradle configuration was not executed locally: offline resolution is missing an uncached artifact and running it online/release builds is out of scope (§2, §5), so the fail-fast guard is covered by Groovy syntax checks, AGP 9.5.1 DSL inspection (done during review) and static regression tests. R8 shrinking was intentionally skipped per §8 open question 1.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Harden Android, iOS, CI and scripts" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 10 — `MockPokemonRepository` Alignment and Test Suite Hygiene (2026-12-07)

- **Start state:** Branch `feat/improvements` at `c6b48c9`; working tree clean.
- **What was done:**
  - `MockPokemonRepository` now validates `PokemonName` before any lookup, resolves the requested name or numeric id against a small catalog (Bulbasaur, Ivysaur, Venusaur, Venusaur-Mega, Charmander, Pikachu), and returns `PokemonNotFoundFailure` for an unknown entry instead of always returning Bulbasaur.
  - The catalog carries per-entry height/weight, stats, abilities, artwork/Home URLs, and form lists whose URLs point at `/pokemon/{form}` and whose own form keeps its types, mirroring `PokemonRepositoryImpl._formsFor`.
  - `getAbilityDetail` resolves by ability name or resource URL from a table that covers every ability used by the catalog (`overgrow`, `chlorophyll`, `blaze`, `static`, `lightning-rod`, `thick-fat`); `getFormDetails` resolves the requested form URL and returns its artwork.
  - `getPokemonIndex` runs the entries through `PokemonFormClassifier.enrichEntries`, so the dev Pokédex shows types and the Venusaur-Mega lineage; `getPokemonIdsForType` derives ids from the catalog; `clearCache()` resets the mutable cache size to 0; the stray U+00AD soft hyphen in the Tackle flavor text is gone.
  - `pumpApp()` installs a fresh `InMemoryHydratedStorage` before building default `TestAppCubits`, so hydrated state cannot leak between tests; the duplicated `_InMemoryStorage` classes in `language_cubit_test.dart` and `critical_journeys_test.dart` now reuse the shared helper.
  - Journey 7 calls `configureDependencies(Environment.dev)` again while keeping the same storage, asserts a different `LanguageCubit` instance hydrates the persisted Italian id, then remounts `MyApp`.
  - Critical journeys replace the `runAsync(Future.delayed)` settling with bounded pumping (the file now runs in ~2 s), drop both `warnIfMissed: false` taps (keyboard submit and `ensureVisible` instead), and add Journey 9 for the `pokefinder://pokemon/pikachu` deep link.
  - Test suite realigned with the documented folders: `test/unit/` (4 files to `test/domain/`, `pokemon_name_translation_test.dart` to `test/widget/`), `test/presentation/` (to `test/widget/`), `test/bootstrap/mobile_storage_initializer_test.dart` and `test/domain/evolution_chain_parser_test.dart` (to `test/repository/`); the pure-function CryPlayButton tests were merged into the existing widget test. The three folders no longer exist.
  - Defective/brittle tests fixed: `game_version_mappings_test.dart` calls `versionsForGroup`; `stat_calculator_test.dart` asserts literal 200/294 and 92/216 values; `preferences_cubit_test.dart` asserts the `clearCache()` boolean and drops unused stubs; `pokemon_detail_bloc_test.dart` asserts the base-form reload count; `detail_game_version_cubit_test.dart` includes `heldItems`; `favorites_cubit_test.dart` calls `toggleFavorite`; `teams_cubit_test.dart` uses form id 10034; `detail_preferences_test.dart` restores `CryAudioController` in `tearDown`; `detail_game_version_selector_test.dart` closes its cubits; `post_build_test.dart` resolves the Dart SDK from `Platform.resolvedExecutable` (deriving the SDK path when the host is `flutter_tester`); `release_hardening_test.dart` replaces brittle substring checks with whitespace-tolerant regexes and asserts the Android/iOS `pokefinder` deep-link schemes.
  - 15 new tests: 12 for `MockPokemonRepository` (validation, name/id lookup, unknown Pokémon, alternate form, form details, full ability table, ability name/URL, unknown ability, enriched index, type ids, unknown form URL, cache reset, height/weight/Home sprites), Journey 9, and the two deep-link scheme assertions.
- **Changed files:**
  - `lib/`: `src/4_repository/repositories/mock_pokemon_repository.dart`.
  - `test/`: `helpers/pump_app.dart`, `application/{detail_game_version_cubit,favorites_cubit,language_cubit,pokemon_detail_bloc,preferences_cubit,teams_cubit}_test.dart`, `domain/{game_version_mappings,stat_calculator}_test.dart`, `domain/{index_suggestions_filter,pokemon_form_classifier,pokemon_index_entry,pokemon_index_filter_helper}_test.dart` (moved from `test/unit/`), `repository/{mock_pokemon_repository,mobile_storage_initializer,evolution_chain_parser}_test.dart`, `integration/critical_journeys_test.dart`, `release_hardening_test.dart`, `scripts/post_build_test.dart`, `widget/{app_router,alternate_forms_widget,cry_play_button,detail_game_version_selector,detail_preferences,evolution_trigger_formatter,game_version_color,pokemon_name_translation,sprite_gallery_widget,stat_bar_color}_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files; `fvm flutter analyze --fatal-infos` → No issues found; `fvm flutter test` → 886/886 passed (871 baseline + 15 new); `bash scripts/coverage.sh 70` → 93.9% total line coverage; `bash scripts/verify.sh` → all checks passed; `fvm dart run build_runner build` → no generated diff; `fvm flutter gen-l10n` → `untranslated_messages.txt` is `{}`.
- **Review outcome:** Independent fresh-context subagent review: no Blocker, no Major, 5 Minor and 5 Nits. Fixed: M1 (the ability table now covers every catalog ability), M3 (Home/Home Shiny variants restored), M4 (per-entry height/weight instead of Bulbasaur values), M5 (tests for `getPokemonIdsForType` and the unknown form URL), plus the `post_build_test` missing-SDK failure message and the `pumpApp` storage-reset doc comment. Kept: M2 (`getPokemonSpecies`/`getEvolutionChain` remain fixed fixtures; this is outside the checkpoint bullet and is now stated in the class doc), Nit 1 (the 1 s mock latency stays; parallel test files keep the wall-clock cost small), Nit 3 (`tearDown` re-registers the same `JustAudioCryController` factory declared by `bootstrap.config.dart`), Nit 5 (the Checkpoint 8 translation-file-location nit still has no better documented folder).
- **Deviations from plan:** `Platform.resolvedExecutable` is `flutter_tester` under `flutter test`, so `post_build_test.dart` derives the bundled Dart SDK from that path instead of invoking it directly. The duplicate `test/presentation/cry_play_button_test.dart` was merged into the existing `test/widget/cry_play_button_test.dart` rather than renamed, because both test the same widget file. `getPokemonSpecies`/`getEvolutionChain` keep their fixed fixtures, as the checkpoint listed only Pokémon and ability lookups. Coverage was run even though no coverage/script file changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Align mock repository and clean up tests" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 11 — Strict Static Analysis (`analysis_options.yaml`) (2026-12-07)

- **Start state:** Branch `feat/improvements` at `9b9f424`; working tree clean.
- **What was done:**
  - `analysis_options.yaml` enables the strict analyzer modes (`strict-casts`, `strict-inference`, `strict-raw-types`) and the lints `unawaited_futures`, `cancel_subscriptions`, `close_sinks`, `avoid_dynamic_calls`; `discarded_futures` stays out as decided in §4.
  - The tightened configuration reported 44 diagnostics, including two real errors (`non_bool_operand`, `argument_type_not_assignable`) caused by `dynamic` locals in `PokemonSummary.fromJson`. All 44 were fixed without a single `// ignore`.
  - `PokemonSummary.fromJson` types its raw JSON locals as `Object?` and the empty `types` fallback as `const <PokemonType>[]`, so only `is` checks run on the payload.
  - `PokeApiCache._fetchShared` replaces the conditional `_inFlight.remove` (whose dropped `Future` triggered `unawaited_futures`) with `removeWhere` plus `identical`, keeping the "clear only our own slot" race protection.
  - `_LoggingBlocObserver.onError` takes `BlocBase<Object?>` instead of the raw type; this is a valid override of `BlocBase<dynamic>`.
  - Fire-and-forget calls now use `unawaited(...)`: cry auto-play in `DetailPage` and the team-detail push in `TeamsListPage`.
  - `showModalBottomSheet<void>` and `showDialog<void>` supply the previously uninferable type argument in `DetailPage` and the three detail widgets.
  - `TeamsCubit.fromJson` and `PokemonTeam.fromJson` type their empty fallback as `const <Object?>[]`.
  - `scripts/generate_canonical_table.dart` casts each decoded result to `Map<String, dynamic>` instead of indexing `dynamic`.
  - Test-only fixes: explicit generics for `ApiClient.get`, `LocalStorage.readEntry` and dartz `right`; awaited `getIt.unregister` (also in `addTearDown`, now async) and `cubit.close()`; `isEmpty` instead of an untyped `const []`; `unawaited(router.push(...))`.
  - Two guard tests in `test/release_hardening_test.dart`: the first parses `analysis_options.yaml` with `package:yaml` and asserts the exact strict modes/lints (and the absence of `discarded_futures`); the second scans `lib/` and `test/` for `// ignore` / `// ignore_for_file` suppressions, skipping generated files with Windows-safe path normalization.
- **Changed files:**
  - `analysis_options.yaml`.
  - `lib/`: `bootstrap.dart`, `src/1_presentation/pages/detail/detail_page.dart`, `src/1_presentation/pages/teams/teams_list_page.dart`, `src/1_presentation/widgets/detail/{ability_detail_bottom_sheet,move_detail_bottom_sheet,sprite_gallery_widget}.dart`, `src/2_application/bloc/teams_cubit/teams_cubit.dart`, `src/3_domain/entities/{pokemon_summary,pokemon_team}.dart`, `src/4_repository/datasources/implementations/poke_api_cache.dart`.
  - `scripts/generate_canonical_table.dart`.
  - `test/`: `release_hardening_test.dart`, `application/{detail_moves_cubit,detail_state}_test.dart`, `integration/critical_journeys_test.dart`, `repository/{dio_api_client,hive_local_storage,pokemon_repository_impl}_test.dart`, `widget/{app_router,detail_widgets,home_page,teams_page}_test.dart`.
  - `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format` on all touched Dart files and `fvm dart format --output=none --set-exit-if-changed .` → 0 changed; `fvm flutter analyze --fatal-infos` → No issues found (44 diagnostics before, 0 after); `fvm flutter test` → 888/888 passed (886 baseline + 2 new guard tests); `bash scripts/coverage.sh 70` → 94.0% total line coverage; `bash scripts/verify.sh` → all checks passed. No ARB or annotated class changed, so `gen-l10n` and `build_runner` were not needed.
- **Review outcome:** Independent fresh-context subagent review: no Blocker, 1 Major, 2 Minor, 2 Nits. The Major (the new suppression guard used POSIX separators and would fail on Windows) was already fixed before the review returned. Also fixed: the suppression regex now catches trailing `// ignore:` comments and no longer matches prose, the test name states the `lib`/`test` scope, the `analysis_options.yaml` assertion parses the YAML instead of grepping text, the `removeWhere` parameter no longer shadows the outer `running` local, and both `addTearDown` hooks await `getIt.unregister`.
- **Deviations from plan:** `scripts/generate_canonical_table.dart` and `scripts/post_build.dart` keep their pre-existing `// ignore_for_file: avoid_print`; the acceptance criterion scopes the no-suppression rule to hand-written `lib/` and `test/`, and replacing `print` with `stdout.writeln` is outside this checkpoint. Coverage was run because `poke_api_cache.dart` and a script changed.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Enforce strict analyzer settings and resolve diagnostics" (SHA visible in `git log`, not self-referenceable).

### Checkpoint 12 — Dependency Bounds, Dead Code Cleanup, Final Polish, and Changelog (2026-12-07)

- **Start state:** Branch `feat/improvements` at `560386e`; working tree clean.
- **What was done:**
  - `pubspec.yaml` bounds: `intl: any` -> `^0.20.0`, and the stale lower bounds now match the resolved versions (`build_runner ^2.16.1`, `json_serializable ^6.15.2`, `hive_ce ^2.23.3`, `meta ^1.19.0`); `pubspec.lock` needed no change.
  - Removed verified dead code: `bold_label_value.dart` (and its widget tests), `extensions/extensions.dart`, the unused `presentation.dart` exports for `about_page.dart`/`route_error_page.dart`, `TypeMatchupGroups.isEmpty`, `PokemonIndexEntry.customDisplayName`, `Language.description`, `EvolutionNode.speciesUrl`, `String.capitalizeWords()`, `PokemonTeam.canAdd`, the no-op `ConstrainedBox(maxWidth: 500)` in `RecentHistoryShelf`, and the stale `usecase`/`usecases` cSpell words. The removed tests covered only the deleted behaviour.
  - Shared UI: `PokedexFilterBottomSheet` reuses `TypeMatchupChart.battleTypes`; a new `pokemonGridDelegate` owns the Pokédex grid breakpoints and 0.85 aspect ratio, and `FavoritesPage` now uses it (1 column below 340 dp, 5 above 1200 dp); `TeamDetailPage` renders its empty members through `EmptyStateView` inside a sliver layout; `AboutPage` and the ability sheet use `SurfaceCard`; redundant 48x48 `SizedBox` wrappers around Material 3 `IconButton`s were removed from `TeamDetailPage` and `TeamSummarySection`.
  - Performance/lifecycle: `PokeTextField` uses `MediaQuery.sizeOf` and one name->entry map per suggestion list instead of a scan per option; `AddToTeamSheet` uses `MediaQuery.viewInsetsOf`; `RecentHistoryShelf` moved outside the `HomeBloc` builder; `PokemonRepositoryImpl` now takes an injected `Clock`, expires the memoized catalog after 24 hours, shares one concurrent catalog load, serves the expired catalog as stale when a refresh fails with a five-minute retry delay, and keeps post-clear loads joinable.
  - DI disposal: `ApiClient` and `LocalStorage` declare `dispose()`, `DioApiClient` closes its `Dio`, and `HiveLocalStorage` joins an in-flight open before closing its box; `bootstrap.config.dart` was regenerated with the dispose hooks and the repository's injected clock.
  - Added the grouped `## [Unreleased]` CHANGELOG entry and updated the catalog lifetime in `docs/ai/skills/flutter-project-conventions.md` (then ran `sync-ai-docs.sh`; the generated copies are gitignored).
  - 5 new tests: 24-hour catalog expiry, failed-refresh fallback plus retry backoff, shared concurrent catalog load, `DioApiClient.dispose` closing Dio, and `HiveLocalStorage.dispose` closing the box.
- **Changed files:**
  - `lib/`: `bootstrap.config.dart`, `src/1_presentation/{presentation.dart,pages/about/about_page.dart,pages/favorites/favorites_page.dart,pages/home/home_page.dart,pages/pokedex_browse/pokedex_browse_page.dart,pages/teams/{add_to_team_sheet,team_detail_page,team_summary_section}.dart}`, `src/1_presentation/widgets/detail/{ability_detail_bottom_sheet,detail_widgets}.dart`, `src/1_presentation/widgets/home/{poke_text_field,recent_history_shelf}.dart`, `src/1_presentation/widgets/pokedex/{pokedex_filter_bottom_sheet,pokemon_grid_delegate(new)}.dart`, `src/1_presentation/extensions/extensions.dart` (deleted), `src/1_presentation/widgets/detail/bold_label_value.dart` (deleted), `src/3_domain/entities/{evolution_chain,language,pokemon_index_entry,pokemon_team}.dart`, `src/3_domain/helpers/{string_casing_extensions,type_matchup_chart}.dart`, `src/4_repository/datasources/abstract/{api_client,local_storage}.dart`, `src/4_repository/datasources/implementations/{dio_api_client,hive_local_storage}.dart`, `src/4_repository/repositories/{mock_pokemon_repository,pokemon_repository_impl}.dart`.
  - `test/`: `repository/{dio_api_client,hive_local_storage,pokemon_repository_impl}_test.dart`, `domain/{pokemon_index_entry,pokemon_team,string_casing_extensions}_test.dart`, `widget/{detail_info_tab,detail_widgets,evolution_chain_widget}_test.dart`.
  - `pubspec.yaml`, `CHANGELOG.md`, `.vscode/settings.json`, `docs/ai/skills/flutter-project-conventions.md`, `docs/improvements/plan.md` (progress log).
- **Verification output:** `fvm dart format --output=none --set-exit-if-changed .` -> 0 changed; `fvm flutter analyze --fatal-infos` -> No issues found; `fvm flutter test` -> 889/889 passed (888 baseline + 5 new - 4 removed); `bash scripts/coverage.sh 70` -> 93.9% total line coverage; `bash scripts/verify.sh` -> all checks passed; `fvm dart run build_runner build` -> no generated diff beyond the expected `bootstrap.config.dart`; `fvm flutter gen-l10n` -> `untranslated_messages.txt` is `{}`; `bash scripts/sync-ai-docs.sh` -> clean.
- **Review outcome:** Independent fresh-context subagent review: no Blocker/Major, 3 Minor, 2 Nits. Fixed: M1 (an expired catalog was dropped when the refresh failed, hiding alternate forms and retrying on every load -> now served as stale with a five-minute backoff), M2 (`clearCache` could orphan a load started during `await _cache.clear()` -> only the pre-clear load is dropped), M3 (field and conventions docs still described the old unbounded memo -> updated and synced), Nit 4 (added a failed-refresh test covering the catalog consumer path). Kept: Nit 5 (the name->entry map keeps the last duplicate, while the old loop kept the first; index names are unique because `enrichEntries` is 1:1, so there is no duplicate to resolve). A second review pass was not needed after these scoped fixes.
- **Deviations from plan:** `dispose()` was added to the `ApiClient` and `LocalStorage` interfaces because `@LazySingleton(as: ...)` makes injectable generate the disposal call against the registered interface type. The `fvm flutter gen-l10n` run was precautionary (no ARB changes) and produced no diff. Coverage was run as required for the final checkpoint.
- **Commit:** the single local commit on `feat/improvements` whose subject is "Tighten dependencies, remove dead code and finish polish" (SHA visible in `git log`, not self-referenceable).

<!--
Template for each checkpoint session:

### Checkpoint N — <Title> (<YYYY-MM-DD>)

- **Start state:** <branch / HEAD SHA / clean check>
- **What was done:** <concise summary of delivered behaviors>
- **Changed files:** <grouped list of touched files>
- **Verification output:** <format, analyze, tests, coverage, l10n/codegen if run>
- **Review outcome:** <issues found and fixed during diff review, or clean>
- **Deviations from plan:** <none, or concrete explanation>
- **Commit:** <short SHA + commit subject>
-->

## 10. Hand-off prompt

```text
Work on the PokeFinder improvements branch `feat/improvements` using `docs/improvements/plan.md`.

1. Verify you are on branch `feat/improvements` and check `git status --short`. If there are unexpected uncommitted code changes from a previous checkpoint, stop and ask the user before proceeding (note: before Checkpoint 1, `docs/improvements/` may still be untracked and should be included in Checkpoint 1's commit or left clean once committed).
2. Read these repo files first:
   - `docs/improvements/plan.md` (especially section 4 Contract, section 8 Open questions, and section 9 Progress log)
   - `docs/ai/context.md`
   - `docs/ai/skills/flutter-project-conventions.md`
   - `docs/localization_policy.md` and `docs/logging_policy.md` (when relevant to the checkpoint)
   - Consult `docs/improvements/audit_report.md` for line-level evidence on any item in the current checkpoint.
   - If your host also provides `flutter-conventions`, `reviewing-code-changes`, or `writing-code-comments` skills, follow them too.
3. Execute ONLY the next incomplete checkpoint from section 6 of `docs/improvements/plan.md`. Complete every bullet and every acceptance criterion in that checkpoint; do not start the following checkpoint.
4. Run all verification commands required by section 5 (`fvm dart format <touched files>`, `fvm flutter analyze --fatal-infos`, `fvm flutter test`, plus `fvm flutter gen-l10n`, `fvm dart run build_runner build`, and `bash scripts/coverage.sh 70` when applicable). Fix every failure before moving on.
5. Review your full `git diff` critically: if your host supports launching a fresh-context review subagent, use it; otherwise perform a dedicated self-review pass checking correctness, edge cases, acceptance criteria, and repo conventions. Fix any confirmed issues and re-run verification.
6. Update section 9 (Progress log) in `docs/improvements/plan.md` with what was done, changed files, verification output, review outcome, and any deviations.
7. Stage all changes for this checkpoint and create ONE local git commit with a clear imperative English commit message (NO AI co-author trailer, NO "Generated with..." line). NEVER run `git push`, `git commit --amend`, or create tags.
8. Stop and reply to the user in Italian with a very brief, human-readable recap (what changed, checks passed, commit subject, and any question if blocked) so the user can push before launching the next checkpoint.
```
