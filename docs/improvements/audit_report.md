# PokeFinder Full Repository Audit

## Scope and Method

This audit covers the full repository (`lib/`, `test/`, `android/`, `ios/`, `scripts/`, `docs/`, `.github/`, `.vscode/`, `pubspec.yaml`, and `analysis_options.yaml`) at commit `602b5e6` (`1.0.0-rc2+3`).

Six independent read-only subagents audited each layer and infrastructure area in parallel (`domain`, `repository/bootstrap`, `application`, `presentation core`, `detail UI`, and `l10n/platform/CI/docs`). Every Major finding and cross-layer pattern was then re-verified directly against source files and installed package sources.

## Verification Baseline

| Check | Result | Notes |
|---|---|---|
| `fvm dart format --output=none --set-exit-if-changed .` | Pass | 298 files checked, 0 changes needed |
| `fvm flutter analyze --fatal-infos` | Pass | 0 issues in 1.5 s |
| `bash scripts/coverage.sh 70` | Pass | 720/720 tests passed; 87.7% total coverage (91.8% hand-written, 63.4% generated) |
| `untranslated_messages.txt` | Pass | `{}` (401/401 ARB keys aligned across EN and IT) |
| AI documentation sync (`docs/ai/` vs generated copies) | Pass | 100% aligned with zero drift |
| Native Android/iOS builds & device UI run | Not run | Release builds require an explicit request; no emulator session was started |

> [!NOTE]
> The repository baseline is healthier than its multi-era history might suggest: architecture layers are clean, the Flutter 3.50 `material_ui` migration is complete, hand-written code has zero `// ignore` suppressions, and 720 tests pass. Most remaining problems are edge-case runtime bugs, incomplete migrations across features, weak static checks, and silent gaps in tests and release configuration.

## Confirmed Decisions

1. **Stricter `analysis_options.yaml` (approved):** Enable `strict-casts`, `strict-inference`, `strict-raw-types`, and async/resource lints (`unawaited_futures`, `cancel_subscriptions`, `close_sinks`, `avoid_dynamic_calls`) and resolve any resulting findings cleanly (`discarded_futures` is omitted to avoid noisy Flutter sync-callback churn).
2. **`scripts/coverage.sh` scope (approved):** Exclude generated files (`*.g.dart`, `app_localizations*.dart`, `bootstrap.config.dart`, `canonical_species_data.dart`) from the coverage calculation so the threshold measures hand-written code accurately.
3. **Legacy alternate-form hydration (approved):** Keep the current canonical fallback in `PokemonSummary.fromJson`. Do not add legacy migration logic.
4. **Remove `flutter_spinkit` (approved):** Replace the single usage (`SpinKitPouringHourGlassRefined`) in [\_loading.dart](../../lib/src/1_presentation/pages/detail/_loading.dart#L17) with Material 3 `CircularProgressIndicator` and remove the dependency from `pubspec.yaml`.

## Blockers

No blockers were found. There are no build-breaking defects, guaranteed launch crashes, or exposed secrets.

## Major Findings (To Fix)

### A. Data Safety, Persistence, and Cache Storage

1. **Unsafe casts in `HydratedCubit.fromJson` can wipe all saved user data on one bad field** — [favorites_cubit.dart](../../lib/src/2_application/bloc/favorites_cubit/favorites_cubit.dart#L116-L126), [recent_history_cubit.dart](../../lib/src/2_application/bloc/recent_history_cubit/recent_history_cubit.dart#L137-L149), [preferences_cubit.dart](../../lib/src/2_application/bloc/preferences_cubit/preferences_cubit.dart#L124-L148), [language_cubit.dart](../../lib/src/2_application/bloc/language_cubit/language_cubit.dart#L53), [favorite_pokemon.dart](../../lib/src/3_domain/entities/favorite_pokemon.dart#L31), [recent_pokemon.dart](../../lib/src/3_domain/entities/recent_pokemon.dart#L13)
   - **Problem:** These parsers use direct `as List<dynamic>?`, `as int?`, `as bool?`, `as num?`, and `as String?` casts instead of `is` checks (unlike `TeamsCubit.fromJson` and `TeamMember.fromJson`).
   - **Failing case:** `HydratedMixin.hydrate()` defaults to `HydrationErrorBehavior.overwrite`. One unexpected field type (such as `'sortOrder': 'idAscending'` or `'isHistoryEnabled': 1`) throws a `TypeError`, resets the cubit to empty, and immediately overwrites persisted user data. In `PreferencesCubit`, `double.nan` survives `.clamp(0.0, 1.0)` and later breaks `toJson`. In `RecentHistoryCubit`, `rawSearches.map((e) => e.toString())` turns corrupt non-string elements into `'null'`/`'123'` chips and does not enforce `kMaxRecentPokemon` / `kMaxRecentSearches`.
   - **Fix:** Replace all `as T?` casts with `is` type checks, verify `raw is num && raw.isFinite` for `cryVolume`, filter `recentSearches` with `whereType<String>()` and cap hydrated lists, and guard `addedAt`/`viewedAt` with `is String` in `FavoritePokemon.fromJson` and `RecentPokemon.fromJson`.

2. **A corrupt Hive cache box can permanently brick all API fetches and "Clear cache"** — [poke_api_cache.dart](../../lib/src/4_repository/datasources/implementations/poke_api_cache.dart#L56-L68), [poke_api_cache.dart](../../lib/src/4_repository/datasources/implementations/poke_api_cache.dart#L125), [hive_local_storage.dart](../../lib/src/4_repository/datasources/implementations/hive_local_storage.dart#L51-L60), [hive_local_storage.dart](../../lib/src/4_repository/datasources/implementations/hive_local_storage.dart#L170-L175)
   - **Problem:** `HiveLocalStorage._getBox()` has no corruption recovery, `PokeApiCache.get()` calls `readEntry` outside `try/catch` (lines 56 and 67), and `_persist()` calls `delete(url)` outside `try/catch` (line 125).
   - **Failing case:** If `data_cache.hive` in the temporary directory becomes corrupt, every online request throws `StorageFailure` before calling `ApiClient`. Because `HiveLocalStorage.clear()` calls `_getBox()` before clearing, tapping "Clear cache" in Settings also fails, leaving the user stuck until they wipe app data. On `forceRefresh: true`, a storage error on line 67 also masks the real network failure.
   - **Fix:** In `HiveLocalStorage._getBox()`, catch corrupt-box errors, call `Hive.deleteBoxFromDisk(_kBoxName)`, reset `_accessOrder`/`_pinnedKeys`, and reopen a clean box; in `clear()`, fall back to deleting the box from disk on open failure. Wrap `readEntry` and `delete` calls in `PokeApiCache` with `try/catch` and log failures.

3. **`HiveLocalStorage.clear()` / `delete()` before first box open leaves ghost LRU keys and breaks `_maxEntries`** — [hive_local_storage.dart](../../lib/src/4_repository/datasources/implementations/hive_local_storage.dart#L51-L60), [hive_local_storage.dart](../../lib/src/4_repository/datasources/implementations/hive_local_storage.dart#L114-L121), [hive_local_storage.dart](../../lib/src/4_repository/datasources/implementations/hive_local_storage.dart#L140-L175)
   - **Problem:** `clear()` and `delete()` update `_accessOrder` and `_pinnedKeys` before `await _getBox()`. Also `_evictLru()` never checks `box.containsKey(key)`, and `write()` evicts with `if` instead of `while` without serializing concurrent writes.
   - **Failing case:** Opening the app and clearing cache from Settings loads old disk keys into `_accessOrder` inside `_getBox()`, then clears the box while keeping ghost keys in `_accessOrder`. Later writes evict ghost keys instead of real entries, letting `box.length` grow up to `2 * _maxEntries`. Concurrent `write()` calls at capacity can also push `box.length` past `_maxEntries` permanently.
   - **Fix:** Mutate `_accessOrder` and `_pinnedKeys` only after `await _getBox()` and the box operation. Skip and purge keys where `!box.containsKey(key)` in `_evictLru()`, evict in a `while` loop, and serialize writes/evictions.

### B. Audio Playback, Networking, and PokeAPI Parsing

4. **`JustAudioCryController` misses runtime playback errors on `just_audio` 0.10.x** — [cry_audio_controller_impl.dart](../../lib/src/4_repository/services/cry_audio_controller_impl.dart#L25-L37)
   - **Problem:** The controller listens for errors via `playbackEventStream.listen(..., onError: ...)`. In `just_audio` 0.10.6, `AudioPlayer` suppresses errors on `playbackEventStream` and publishes them on `player.errorStream` (and `PlaybackEvent.errorCode`).
   - **Failing case:** On iOS, `just_audio_media_kit` reports open and decode failures through `errorCode` without rejecting `load()`, so failed cries hang for the full 10-second timeout instead of becoming `unavailable` right away. Runtime playback errors never trigger `onError`. The unit test in [cry_audio_controller_impl_test.dart](../../test/repository/cry_audio_controller_impl_test.dart#L123-L134) masks this by pushing errors onto a mock `playbackEventStream`.
   - **Fix:** Subscribe to `_player.errorStream` (canceling it in `dispose()`), set `_unavailable = true` and `_loading = false`, emit state, and update tests to drive `errorStream`.

5. **`JustAudioCryController` can wedge `_loading = true` forever and leak unhandled player exceptions** — [cry_audio_controller_impl.dart](../../lib/src/4_repository/services/cry_audio_controller_impl.dart#L85-L169)
   - **Problem:** `play(url)` checks `if (isCurrent && !_unavailable)` without checking `!_loading`, and calls to `_player.play()`, `seek()`, `stop()`, and `setVolume()` have no `try/catch`. On timeout, `_load()` does not stop the underlying native load.
   - **Failing case:** Calling `play(url)` for the same URL while `_load()` is still running increments `_generation`, enters the fast path while `_loading` is `true`, and causes `_load()`'s `finally` block (`if (generation == _generation)`) to skip resetting `_loading = false`. The cry button stays stuck on a spinner. Unawaited calls from [detail_page.dart](../../lib/src/1_presentation/pages/detail/detail_page.dart#L75) and [cry_play_button.dart](../../lib/src/1_presentation/widgets/detail/cry_play_button.dart#L91-L93) also leak player exceptions as unhandled async errors.
   - **Fix:** Require `!_loading && _player.processingState != ProcessingState.idle` in `play()`'s fast path, wrap player calls in `try/catch` (marking `_unavailable = true` on playback failures), and call `_player.stop()` (ignoring errors) on timeout.

6. **Non-nullable `Cries.latest` (and `RawPokemon.height`/`weight`) fail detail loads when PokeAPI returns `null`** — [cries.dart](../../lib/src/4_repository/models/raw_pokemon/attributes/cries.dart#L9-L10), [raw_pokemon.dart](../../lib/src/4_repository/models/raw_pokemon/raw_pokemon.dart#L36-L42), [pokemon_repository_impl.dart](../../lib/src/4_repository/repositories/pokemon_repository_impl.dart#L186)
   - **Problem:** `Cries.latest` is declared non-nullable `String`, even though PokeAPI v2 returns `"latest": null` for alternate forms and newly added entries without `.ogg` files (and marks `height`/`weight` nullable too).
   - **Failing case:** Deserializing such a Pokémon throws `TypeError` in `cries.g.dart`, mapping to `InvalidResponseFailure` and breaking the entire detail page even though the UI already handles `pokemon.cry.isEmpty`.
   - **Fix:** Make `Cries.latest` nullable (`String?`), make `RawPokemon.cries` nullable (and default null `height`/`weight` to `0.0`), map `cry: rawPokemon.cries?.latest ?? ''`, and run `build_runner`.

7. **`DioApiClient` fails to unwrap `FormatException` and `SocketException` inside `DioExceptionType.unknown`** — [dio_api_client.dart](../../lib/src/4_repository/datasources/implementations/dio_api_client.dart#L19-L43)
   - **Problem:** In `dio` 5.11.1, non-`DioException` errors thrown by `BackgroundTransformer` or `IOHttpClientAdapter` are wrapped in `DioException(type: DioExceptionType.unknown, error: originalError)`.
   - **Failing case:** Malformed JSON (`FormatException`) and mid-flight socket drops (`SocketException`) hit `on DioException` on line 19 instead of lines 36-40 and map to `UnexpectedFailure` instead of `InvalidResponseFailure` or `NetworkUnavailableFailure`.
   - **Fix:** Inside `on DioException`, rethrow `e.error` when `e.error is FormatException`, treat `e.error is SocketException` as `isConnectionError = true`, and add tests with wrapped `DioExceptionType.unknown`.

### C. Async Concurrency and Bloc/Cubit Lifecycles

8. **Missing `isClosed` guards and `refreshCacheSize()`/`clearCache()` race in `PreferencesCubit`** — [preferences_cubit.dart](../../lib/src/2_application/bloc/preferences_cubit/preferences_cubit.dart#L94-L120)
   - **Problem:** Neither `refreshCacheSize()` nor `clearCache()` checks `if (isClosed) return;` after `await`, and they share no generation counter.
   - **Failing case:** Closing the cubit during an async call throws `StateError`. Also, if `SettingsPage.initState` starts a slow `refreshCacheSize()` and the user taps "Clear cache" before it finishes, the stale byte count overwrites `0` after the cache was cleared.
   - **Fix:** Add `if (isClosed) return;` after every `await` and track an integer generation counter incremented by both methods.

9. **Stale-request overwrite and spurious rebuild emissions in `PokemonListCubit`** — [pokemon_list_cubit.dart](../../lib/src/2_application/bloc/pokemon_list_cubit/pokemon_list_cubit.dart#L22-L56)
   - **Problem:** `_load()` has no per-name request token (unlike `ComparisonCubit._requests`), and `_setAll()` emits a newly allocated `List` even when `name` is no longer in `_names`.
   - **Failing case:** Removing and re-adding a team member (or double-tapping Retry) can let an older failing request overwrite a newer loaded `PokemonLoaded` entry. Also every completion for a removed member emits a fresh `List` reference, triggering unnecessary `TeamSummarySection` rebuilds.
   - **Fix:** Track per-name request tokens in a `Map<String, Object>`, drop stale completions, and return early from `_setAll()` if `!_names.contains(name)`.

10. **Overlapping index fetches lack `restartable()` and `emit.isDone` in `PokedexBloc` and `HomeBloc`** — [pokedex_bloc.dart](../../lib/src/2_application/bloc/pokedex_bloc/pokedex_bloc.dart#L27), [pokedex_bloc.dart](../../lib/src/2_application/bloc/pokedex_bloc/pokedex_bloc.dart#L114-L168), [home_bloc.dart](../../lib/src/2_application/bloc/home_bloc/home_bloc.dart#L22), [home_bloc.dart](../../lib/src/2_application/bloc/home_bloc/home_bloc.dart#L56-L78)
    - **Problem:** Both `_onFetchIndex` and `_onLoadIndex` run with `concurrent()` and omit `if (emit.isDone) return;` after `await`, contrary to `flutter-project-conventions.md`.
    - **Failing case:** Overlapping initial fetch + pull-to-refresh in `PokedexBloc` can let an older stale response overwrite a newer fresh result or dismiss `RefreshIndicator` early. Tapping Retry twice in `HomeBloc` can let an older failure overwrite a newer success with `indexFailure`.
    - **Fix:** Register both handlers with `transformer: restartable()` and check `if (emit.isDone) return;` right after `await`.

11. **Overlapping `LoadCubit.load()` calls can overwrite `LoadSuccess` with a stale `LoadFailure`** — [load_cubit.dart](../../lib/src/2_application/bloc/load_cubit/load_cubit.dart#L16-L25)
    - **Problem:** `load()` has no generation guard and does not check `isClosed` before its first `emit`.
    - **Failing case:** Double-tapping Retry on `FailureRetryCard` (species, evolution, move, or ability sheets) runs two concurrent loaders; a slower failing call can overwrite a faster `LoadSuccess`.
    - **Fix:** Add `if (isClosed) return;` at entry and track a `_generation` counter to ignore stale completions.

### D. Domain Logic and Pokémon Feature Bugs

12. **Evolution chain taps 404 for species whose PokeAPI `/pokemon/` slug requires a form suffix** — [evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart#L282)
    - **Problem:** Tapping an evolution node pushes `AppRoutes.pokemon(node.speciesName)`, which requests `/api/v2/pokemon/{speciesName}` directly.
    - **Failing case:** For ~15+ PokeAPI species whose default Pokémon slug differs from their species slug (`aegislash` -> `aegislash-shield`, `lycanroc` -> `lycanroc-midday`, `toxtricity` -> `toxtricity-amped`, `urshifu` -> `urshifu-single-strike`, `meowstic` -> `meowstic-male`, `darmanitan` -> `darmanitan-standard`, `palafin` -> `palafin-zero`, `maushold` -> `maushold-family-of-four`, `dudunsparce` -> `dudunsparce-two-segment`, and others), tapping the evolution node lands on a 404 `DetailFailure` screen.
    - **Fix:** Resolve the default `/pokemon/` slug via `PokemonFormClassifier.resolveParentSpeciesName(node.speciesId, fallback: node.speciesName)` (or push `node.speciesId.toString()` when `node.speciesId > 0`).

13. **Evolution chain drops Stage 3 whenever the root branches** — [evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart#L95-L125), [evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart#L208-L252)
    - **Problem:** When `rootNode.evolvesTo.length > 1`, `_EvolutionStepRow` renders only the immediate child `toNode` and never recurses into `toNode.evolvesTo`.
    - **Failing case:** In the Wurmple (`wurmple -> silcoon -> beautifly` / `cascoon -> dustox`) and Applin (`applin -> dipplin -> hydrapple`) chains, Beautifly, Dustox, and Hydrapple disappear completely — even on their own detail screens.
    - **Fix:** Recurse into `branch.evolvesTo` inside each root branch (for example by rendering `_buildChainRow(context, branch)` inside a horizontal scroll view per branch) and remove the unused `fromNode` field on `_EvolutionStepRow`.

14. **Detail header shiny toggle downgrades from official artwork to a 96×96 pixel sprite** — [detail_page.dart](../../lib/src/1_presentation/pages/detail/detail_page.dart#L251-L252), [pokemon.dart](../../lib/src/3_domain/entities/pokemon.dart#L165-L177)
    - **Problem:** `DetailPage` passes `formDetails.spriteDefault` and `formDetails.spriteShiny` instead of `formDetails.artworkDefault` and `formDetails.artworkShiny`. `artworkShiny` is computed on `PokemonFormDetails` but never read anywhere in `lib/`.
    - **Failing case:** Enabling shiny mode in the header replaces crisp 475×475 official artwork with a blurry upscaled 96×96 pixel sprite even when shiny official artwork is available.
    - **Fix:** Pass `spriteDefault: formDetails.artworkDefault` and `spriteShiny: formDetails.artworkShiny` to `DetailHeader`.

15. **`-mega-z` forms are misclassified, misformatted, and given wrong badges** — [pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L77-L81), [pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L171-L174), [pokemon_index_entry.dart](../../lib/src/3_domain/entities/pokemon_index_entry.dart#L145-L150)
    - **Problem:** `isMegaFormName` explicitly recognizes `-mega-z`, but `classifyCategory`, `formatDisplayName`, and `formBadgeText` only handle `-mega`, `-mega-x`, and `-mega-y`.
    - **Failing case:** `absol-mega-z` is classified as `battleMode` instead of `mega`, excluded from `PokedexFormFilter.mega`, formatted as `'Absol (Mega Z)'` instead of `'Mega Absol Z'`, and badged `'Z'` instead of `'MEGA Z'`.
    - **Fix:** Reuse `isMegaFormName(name)` in `classifyCategory`, handle `-mega-z` in `formatDisplayName` (`'Mega $cleanParent Z'`) and `formBadgeText` (`'MEGA Z'`), and add unit tests.

16. **Vestigial `-mega` entries leak into Pokédex browsing, Mega filter, and Home autocomplete** — [pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L242-L299), [pokemon_index_filter_helper.dart](../../lib/src/3_domain/helpers/pokemon_index_filter_helper.dart#L41-L110), [index_suggestions_filter.dart](../../lib/src/3_domain/helpers/index_suggestions_filter.dart#L15-L24)
    - **Problem:** `enrichEntries` checks `hasRealForm(entry.name)` only when building `formsByParentId`, but still keeps vestigial `-mega` entries (such as `staraptor-mega` or `pikachu-mega`) in the returned catalog. Neither `filterAndSort` nor `filterIndexSuggestions` filters them out.
    - **Failing case:** Browsing Pokédex with `All` or `Mega`, or typing `"mega"` / `"staraptor"` in search/autocomplete, exposes vestigial `-mega` entries that the detail screen excludes.
    - **Fix:** Drop entries failing `PokemonFormClassifier.hasRealForm(entry.name)` in `enrichEntries` (and add a regression test with `staraptor` + `staraptor-mega`).

17. **Multi-variant regional, Gigantamax, and battle-mode forms collapse to identical names and badges** — [pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L179-L195), [pokemon_index_entry.dart](../../lib/src/3_domain/entities/pokemon_index_entry.dart#L161-L167)
    - **Problem:** Regional and G-Max formatters ignore sub-form suffixes, and `_resolveBattleBadge` takes only the substring after the last hyphen.
    - **Failing case:** All three Paldean Tauros breeds render as `'Paldean Tauros'` / `'Tauros di Paldea'`; both Galarian Darmanitan forms render as `'Galarian Darmanitan'`; both Urshifu G-Max forms render as `'Gigantamax Urshifu'`; all three Ogerpon masks get badge `'MASK'`; `urshifu-rapid-strike` gets `'STRIKE'`; `oricorio-pom-pom` gets `'POM'`.
    - **Fix:** Preserve trailing sub-form qualifiers in regional/G-Max names, and derive battle badges by stripping the canonical species prefix instead of taking only the final hyphen token.

18. **`SpriteGalleryHelper.buildAllVariants` duplicates `artworkDefault` into `frontDefault` and breaks its `null` URL contract** — [sprite_gallery_helper.dart](../../lib/src/3_domain/helpers/sprite_gallery_helper.dart#L24-L27)
    - **Problem:** Line 26 sets `frontDefault`'s URL to `pokemon.sprites.frontDefault ?? pokemon.sprite`, where `pokemon.sprite` is the fallback primary sprite (`artworkDefault ?? frontDefault ?? frontShiny ?? backDefault ?? ''`).
    - **Failing case:** Any form with `artworkDefault` but no `frontDefault` renders `artworkDefault` twice (second time mislabeled "Front"). When all sprites are missing, `frontDefault` gets `url: ''` instead of `null`, breaking the documented contract.
    - **Fix:** Use `url: pokemon.sprites.frontDefault` directly and update [sprite_gallery_helper_test.dart](../../test/domain/sprite_gallery_helper_test.dart#L145-L150).

19. **`PokemonName` value object does not extend `Equatable`** — [pokemon_name.dart](../../lib/src/3_domain/value_objects/pokemon_name.dart#L19-L32)
    - **Problem:** Violates `flutter-project-conventions.md` (`value_objects/ — pure Dart, Equatable`). `PokemonName('pikachu') == PokemonName('pikachu')` is `false`.
    - **Concrete cost:** 13 mocktail stubs/verifications across [pokemon_detail_bloc_test.dart](../../test/application/pokemon_detail_bloc_test.dart#L80) and [critical_journeys_test.dart](../../test/integration/critical_journeys_test.dart#L460) need verbose `predicate<PokemonName>` workarounds, and using `PokemonName` in any `Equatable` state or `Set`/`Map` fails silently.
    - **Fix:** Make `PokemonName extends Equatable` with `props => [value]`.

### E. UI Lifecycles, Layouts, and Localization

20. **Action `SnackBar`s stay pinned forever and crash or drop taps on deactivated `BuildContext`** — [comparison_toggle.dart](../../lib/src/1_presentation/helpers/comparison_toggle.dart#L16-L27), [add_to_team_sheet.dart](../../lib/src/1_presentation/pages/teams/add_to_team_sheet.dart#L48-L80), [detail_page.dart](../../lib/src/1_presentation/pages/detail/detail_page.dart#L100-L113)
    - **Problem:** Under Flutter 3.50 / `material_ui`, a `SnackBar` with an `action` never auto-dismisses unless `persist: false` is set. Only `comparison_toggle.dart` sets `persist: false`; both `add_to_team_sheet.dart` (2 snackbars) and `detail_page.dart` (form-failure snackbar) omit it. In addition, `comparison_toggle.dart:24` and `detail_page.dart:108` call `context.push` / `context.read` inside `SnackBarAction.onPressed` without checking `context.mounted` or capturing the router/bloc safely.
    - **Failing case:** Adding a Pokémon to a team or failing a form load leaves the snackbar pinned indefinitely. Scrolling a `PokemonCard` offscreen, unfavoriting it, or popping `DetailPage` and then tapping the SnackBar action crashes (`Looking up a deactivated widget's ancestor is unsafe`) in `comparison_toggle.dart` and `detail_page.dart`, or silently does nothing in `add_to_team_sheet.dart`.
    - **Fix:** Add `persist: false` to all action snackbars. Capture `final router = GoRouter.of(context);` before `showSnackBar` in `comparison_toggle.dart` and `add_to_team_sheet.dart`, and guard `detail_page.dart:108` with `if (!context.mounted) return;`.

21. **Debounced search `BlocListener` erases in-progress typing in Pokédex Browse** — [pokedex_browse_page.dart](../../lib/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart#L66-L72)
    - **Problem:** When the 250 ms debounced `PokedexSearchQueryChangedEvent` emits `filters.query`, the listener overwrites `_searchController.text` whenever it differs from `state.filters.query`.
    - **Failing case:** Typing `"pika"`, pausing ~250 ms, and typing `"c"` as the debounced emission lands resets the field back to `"pika"`, dropping `"c"` and resetting cursor/IME state.
    - **Fix:** Sync `_searchController` from bloc state only on external clears (`current.filters.query.isEmpty` or when the search field does not hold focus).

22. **`FormSelectionBottomSheet` keeps stale `widget.pokemon` and `widget.typeColor` after in-sheet form switches** — [form_selection_bottom_sheet.dart](../../lib/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart#L72), [form_selection_bottom_sheet.dart](../../lib/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart#L195-L237)
    - **Problem:** The sheet stays open across switches, yet reads `widget.pokemon` (for rollback and form list) and `widget.typeColor` from the initial snapshot instead of live `PokemonDetailSuccess` state.
    - **Failing case:** Switching Form A -> Form B (succeeds) -> Form C (fails offline) and tapping "Reset to default form" re-requests Form A over the network (failing again offline) instead of clearing the error or staying on Form B. Switching to a form with a different primary type also keeps the old highlight color.
    - **Fix:** Read `pokemon`, `forms`, `speciesName`, and `typeColor` from the live `BlocBuilder` state, and use `ClearPokemonFormFailureEvent` to dismiss form errors cleanly.

23. **Horizontal overflows and crushed headers on compact phones (320 dp), Italian locale, and 2.0× text scale** — [form_selection_bottom_sheet.dart](../../lib/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart#L178-L213), [ability_detail_bottom_sheet.dart](../../lib/src/1_presentation/widgets/detail/ability_detail_bottom_sheet.dart#L72-L108), [move_detail_bottom_sheet.dart](../../lib/src/1_presentation/widgets/detail/move_detail_bottom_sheet.dart#L112-L136), [\_app_bar.dart](../../lib/src/1_presentation/pages/detail/_app_bar.dart#L58-L111), [comparison_page.dart](../../lib/src/1_presentation/pages/comparison/comparison_page.dart#L137-L167)
    - **Problem & failing cases:**
      - `FormSelectionBottomSheet` puts Retry + "Ripristina forma predefinita" side by side in an unconstrained `Row` (overflows on 320 dp even at 1.0× in Italian, and at 2.0× on 390 dp).
      - `AbilityDetailBottomSheet` puts the ability name and `HIDDEN`/`NASCOSTA` badge in a `Row` without `Flexible`/`Wrap` (overflows on long names or 2.0× text scale).
      - `MoveDetailBottomSheet` places stat badges in unbreakable `Row`s (overflows at 2.0× on 320 dp in Italian).
      - `DetailAppBar` places 5 `IconButton`s (240 dp) + `BackButton` (56 dp) + offline stale icon (36 dp) = 332 dp, overflowing 320 dp phones when `isStale: true` and crushing the title.
      - `ComparisonPage._SlotHeader` puts two 48 dp `IconButton`s beside the Pokémon name inside a 146 dp column, squeezing names into ~50 dp.
    - **Fix:** Replace rigid `Row`s in the three bottom sheets with `Wrap`/`Flexible`. Move secondary `DetailAppBar` actions into a `PopupMenuButton` on narrow widths (or move the stale badge into the body). Place the comparison column's action buttons on the dex-number row above a full-width Pokémon name.

24. **Team summary and alternate-form display bugs** — [team_summary_section.dart](../../lib/src/1_presentation/pages/teams/team_summary_section.dart#L73), [team_summary_section.dart](../../lib/src/1_presentation/pages/teams/team_summary_section.dart#L92-L93), [team_summary_section.dart](../../lib/src/1_presentation/pages/teams/team_summary_section.dart#L183), [comparison_page.dart](../../lib/src/1_presentation/pages/comparison/comparison_page.dart#L143), [team_detail_page.dart](../../lib/src/1_presentation/pages/teams/team_detail_page.dart#L275)
    - **Problem & failing cases:**
      - `TeamSummarySection` renders raw `widget.members[i].pokemon.name` (e.g. `charizard-mega-x`, `mr-mime`) on load failure and ignores the typed `PokemonFailure` reason.
      - `TeamSummarySection` sets `isLoading = loaded.isEmpty && !failed.contains(true)`, which is `true` for an empty team, rendering `''` instead of `t.noData` under Type coverage.
      - `ComparisonPage` and `TeamDetailPage` display `entry.formattedId`, showing raw internal IDs (`#10034`) for alternate forms instead of `#0006` (unlike `PokemonCard` and `RecentHistoryShelf`).
    - **Fix:** Format member names via `context.translatePokemonIndexEntry(...)` and show `failure.localizedMessage(context)`, guard `isLoading` with `widget.members.isNotEmpty`, and display `entry.isAlternateForm ? entry.dexNumberDisplay : entry.formattedId` consistently.

25. **Localization bugs violating `docs/localization_policy.md`** — [evolution_trigger_formatter.dart](../../lib/src/1_presentation/helpers/evolution_trigger_formatter.dart#L40-L48), [evolution_trigger_formatter.dart](../../lib/src/1_presentation/helpers/evolution_trigger_formatter.dart#L184-L187), [translation_helper.dart](../../lib/l10n/translation_helper.dart#L56), [translation_helper.dart](../../lib/l10n/translation_helper.dart#L257-L259), [string_casing_extensions.dart](../../lib/src/3_domain/helpers/string_casing_extensions.dart#L22-L27)
    - **Problem & failing cases:**
      - `EvolutionTriggerFormatter` formats `knownMoveType` with hardcoded English `'$typeName move'`, rendering `"Conosce Folletto move"` in Italian (e.g. Eevee -> Sylveon).
      - `translateLocationSlug` strips `-area` before querying `locationsDb`, making three valid Italian Sinnoh entries unreachable (`fight-area`, `resort-area`, `survival-area` fall back to English).
      - `EvolutionTriggerFormatter._locationName` indexes `locationsDb` directly instead of calling `translateLocationSlug`, bypassing `_slugAliases` so `mt-coronet` renders `"Mt Coronet"` instead of `"Monte Corona"`.
      - `translateType` falls back to `typeName.capitalize()` (leaving hyphens raw) instead of `toDisplayCase()`, and `toDisplayCase()` does not lowercase tail characters (leaving `'MYSTERY-ITEM'` as ALL-CAPS `'MYSTERY ITEM'`). [translation_coverage_test.dart](../../test/widget/translation_coverage_test.dart#L107-L129) misses both cases.
    - **Fix:** Add an ARB template `evolutionTriggerMoveType`, check exact `db` matches before stripping `-area` in `translateLocationSlug`, delegate `_locationName` (and `_moveName`) to `translateLocationSlug` / `translateMoveSlug`, switch `translateType` fallback to `toDisplayCase()`, lowercase words inside `toDisplayCase()`, and expand `translation_coverage_test.dart`.

26. **Missing `FocusManager.instance.primaryFocus?.unfocus()` before navigation pushes** — [\_drawer.dart](../../lib/src/1_presentation/pages/home/_drawer.dart#L47-L50), [pokemon_card.dart](../../lib/src/1_presentation/widgets/pokedex/pokemon_card.dart#L132), [pokedex_browse_page.dart](../../lib/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart#L47), [pokedex_browse_page.dart](../../lib/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart#L100-L120)
    - **Problem:** Pushing routes from `HomeDrawer`, `PokemonCard`, or `PokedexBrowsePage` actions does not unfocus active search fields, contrary to `flutter-project-conventions.md`.
    - **Failing case:** Returning from a pushed route re-opens the soft keyboard (and autocomplete overlay on Home) unexpectedly.
    - **Fix:** Call `FocusManager.instance.primaryFocus?.unfocus();` before each push and before opening `PokedexFilterBottomSheet`.

### F. Release Configuration, Privacy Logging, and Test Integrity

27. **Android `prod` release builds silently fall back to debug signing** — [build.gradle](../../android/app/build.gradle#L87-L93)
    - **Problem:** `signingConfig = hasSigning ? signingConfigs.release : signingConfigs.debug` applies to both `dev` and `prod`. Also `hasSigning` does not verify all four required signing properties (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`).
    - **Failing case:** Running `flutter build appbundle --flavor prod --release` without `key.properties` or signing env vars silently produces a debug-signed bundle instead of failing fast.
    - **Fix:** Validate all four signing values (including that `storeFile` exists) and fail Gradle configuration if `prodRelease` lacks release signing; restrict debug fallback strictly to `devRelease`.

28. **iOS flavors lack per-flavor display name and Italian bundle localization** — [Info.plist](../../ios/Runner/Info.plist#L9-L10), [project.pbxproj](../../ios/Runner.xcodeproj/project.pbxproj#L270-L273)
    - **Problem:** `CFBundleDisplayName` is hardcoded to `Pokefinder` (contradicting `README.md:89-90` and Android's `Pokefinder Dev`), and neither `CFBundleLocalizations` nor `knownRegions` includes `it`.
    - **Failing case:** Side-by-side `dev` and `prod` installs on iOS have identical launcher names, and iOS system controls (Copy/Paste menus, per-app Settings language picker, App Store language metadata) stay English on Italian devices.
    - **Fix:** Add `APP_DISPLAY_NAME` per build configuration (`Pokefinder Dev` vs `Pokefinder`), use `$(APP_DISPLAY_NAME)` in `Info.plist`, and declare `CFBundleLocalizations` (`en`, `it`).

29. **CI has zero iOS build verification** — [ci.yml](../../.github/workflows/ci.yml#L80-L107)
    - **Problem:** Although PokeFinder targets Android and iOS 15+, CI only runs `flutter build apk --flavor dev --release` on `ubuntu-latest`.
    - **Concrete cost:** Native iOS regressions (`Podfile`, SwiftPM, `Info.plist`, `AppDelegate.swift`, Xcode schemes) pass CI undetected.
    - **Fix:** Add a `macos-latest` job running `flutter build ios --flavor dev --no-codesign` (at least on `main` or PRs touching `ios/` or `pubspec.*`).

30. **Logging privacy and `docs/logging_policy.md` enforcement drift** — [teams_cubit.dart](../../lib/src/2_application/bloc/teams_cubit/teams_cubit.dart#L85-L99), [pokedex_bloc.dart](../../lib/src/2_application/bloc/pokedex_bloc/pokedex_bloc.dart#L88), [logging_interceptor.dart](../../lib/src/4_repository/interceptors/logging_interceptor.dart#L42-L44), [release_hardening_test.dart](../../test/release_hardening_test.dart#L1-L52), [logging_policy.md](../../docs/logging_policy.md#L38-L40)
    - **Problem:** `TeamsCubit` logs free-form user team names without `sanitizeQueryForLog`. `PokedexBloc._applyFilters` logs `$filters`, relying implicitly on `EquatableConfig.stringify` staying `false` in release. `LoggingInterceptor.onRequest` logs `options.headers` without `_truncate(...)`. Finally, `test/release_hardening_test.dart` has zero redaction or truncation assertions (leaving `sanitizeQueryForLog` with no dedicated unit test), contradicting `docs/logging_policy.md:38-40`.
    - **Fix:** Wrap `displayName` and `filters.query` with `sanitizeQueryForLog`, truncate `options.headers` in `LoggingInterceptor`, and add dedicated redaction and truncation tests to `release_hardening_test.dart`.

31. **Broken persistence test in Journey 7 and cross-test `HydratedBloc.storage` leaks in `TestAppCubits`** — [critical_journeys_test.dart](../../test/integration/critical_journeys_test.dart#L705-L716), [pump_app.dart](../../test/helpers/pump_app.dart#L36)
    - **Problem:** Journey 7 ("Language persistence across restart") remounts `MyApp` without resetting `getIt` or recreating `LanguageCubit`, so it reads the same in-memory singleton and never tests `fromJson` hydration. Meanwhile, `TestAppCubits` reuses one static `InMemoryHydratedStorage` across all tests in 25 files that call `tester.pumpApp(...)`, creating hidden test-order coupling.
    - **Fix:** Re-run `configureDependencies(Environment.dev)` with the same storage instance in Journey 7 so a fresh `LanguageCubit` hydrates from disk, and reset `HydratedBloc.storage = InMemoryHydratedStorage()` in `pumpApp()` when creating default cubits.

## Minor Findings (To Fix)

### Repository, Cache, and Startup

- **`PokeApiCache` post-clear races and N× duplicate disk writes** ([poke_api_cache.dart](../../lib/src/4_repository/datasources/implementations/poke_api_cache.dart#L62-L126)): `clear()` leaves `_inFlight` active so post-clear callers can join a pre-clear future; a slow pre-clear `_persist` resuming after a newer write can delete the newer entry on line 125; and `_persist` runs once per joined caller instead of once per shared request (duplicating ~130 KB catalog writes on cold start).
- **`getMoveDetail` omits `TextNormalizer.cleanPokeApiText`** ([pokemon_repository_impl.dart](../../lib/src/4_repository/repositories/pokemon_repository_impl.dart#L330-L335), [move_detail_bottom_sheet.dart](../../lib/src/1_presentation/widgets/detail/move_detail_bottom_sheet.dart#L146)): Unlike species and abilities, move flavor text leaves PokeAPI `\f` form-feed and `\r` characters visible.
- **Startup retry re-entry race, unlogged errors, and missing `Bloc.observer`** ([main.dart](../../lib/main.dart#L23-L54), [bootstrap.dart](../../lib/bootstrap.dart#L17-L20), [mobile_storage_initializer.dart](../../lib/bootstrap/mobile_storage_initializer.dart#L38-L40)): Double-tapping Retry on `StartupErrorPage` can race `getIt.reset()`/`init()` and re-lock `hydrated_box.lock`; startup exceptions are not logged with stack traces; and without a `Bloc.observer`, `HydratedBloc` read/write errors reported via `onError` are silently dropped.
- **`MockPokemonRepository` diverges from `PokemonRepositoryImpl`** ([mock_pokemon_repository.dart](../../lib/src/4_repository/repositories/mock_pokemon_repository.dart#L8-L304)): Ignores requested Pokémon/ability names (always returning Bulbasaur/Overgrow), skips `PokemonName` validation, does not reset `getCacheSize()` after `clearCache()`, omits `enrichEntries` and alternate forms, uses pixel sprites instead of artwork, and contains a stray U+00AD soft hyphen at line 181.
- **Unused required DTO fields and missing `FileSystemException` mapping** ([raw_game_index.dart](../../lib/src/4_repository/models/raw_pokemon/attributes/game_indices/raw_game_index.dart#L11), [stat_container.dart](../../lib/src/4_repository/models/raw_pokemon/attributes/stats/stat_container.dart#L16), [stat.dart](../../lib/src/4_repository/models/raw_pokemon/attributes/stats/stat.dart#L10), [pokemon_repository_impl.dart](../../lib/src/4_repository/repositories/pokemon_repository_impl.dart#L531-L532)): Drop unused required JSON fields (`gameIndex`, `effort`, `Stat.url`) and map `FileSystemException` to `StorageFailure`.
- **`LoggingInterceptor.onError` logs `— null`** ([logging_interceptor.dart](../../lib/src/4_repository/interceptors/logging_interceptor.dart#L84)): Use `err.message ?? err.type.name` when `DioException.message` is null.

### Application Layer

- **Missing `_unset` sentinel in `copyWith`** ([detail_state.dart](../../lib/src/2_application/bloc/detail_bloc/detail_state.dart#L83-L92), [detail_moves_cubit.dart](../../lib/src/2_application/bloc/detail_bloc/detail_moves_cubit.dart#L41-L48)): `PokemonDetailSuccess.encounters` and `DetailMovesState.selectedVersionGroup` cannot be cleared to `null` via `copyWith`.
- **`DetailMovesCubit` emits twice per filter change and has input-order-dependent deduplication** ([detail_moves_cubit.dart](../../lib/src/2_application/bloc/detail_bloc/detail_moves_cubit.dart#L87-L152)): Combine filter update + filtering into one `emit`, and break `levelLearnedAt == 0` ties with `_methodRank(move) < _methodRank(existing)`.
- **Older patterns in `PokemonDetailBloc`** ([detail_bloc.dart](../../lib/src/2_application/bloc/detail_bloc/detail_bloc.dart#L48-L210), [detail_event.dart](../../lib/src/2_application/bloc/detail_bloc/detail_event.dart#L4-L56), [detail_state.dart](../../lib/src/2_application/bloc/detail_bloc/detail_state.dart#L57-L66)): Make `Emitter`-taking handlers private, convert `PokemonDetailEvent` to `sealed class ... extends Equatable`, simplify redundant `summary` fallbacks, and wire `ClearPokemonFormFailureEvent` into `FormSelectionBottomSheet`.

### Domain Layer

- **Barrel drift** ([domain.dart](../../lib/src/3_domain/domain.dart#L1-L42), [entities.dart](../../lib/src/3_domain/entities/entities.dart#L1-L10)): Export `entities/learn_method.dart` from `domain.dart` and remove unused stale `entities/entities.dart`.
- **Empty-string fallback short-circuits** ([ability_detail.dart](../../lib/src/3_domain/entities/ability_detail.dart#L28-L37), [pokemon_species.dart](../../lib/src/3_domain/entities/pokemon_species.dart#L46-L96)): Empty strings in `effects`, `shortEffects`, `genera`, or `flavorTexts` block fallback to non-empty entries or English text.
- **Boundary validation gaps in JSON factories** ([pokemon_summary.dart](../../lib/src/3_domain/entities/pokemon_summary.dart#L53-L54), [pokemon_team.dart](../../lib/src/3_domain/entities/pokemon_team.dart#L99)): Reject `parentSpeciesId <= 0`, normalize blank `parentSpeciesName` to `null`, and avoid stringifying non-scalar `team.id` maps/booleans.
- **Punctuated species name duplication in `_formatSuffixName`** ([pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L424-L433)): Strip the raw slug prefix rather than transforming `cleanParent` (which breaks on `mr-mime`, `mime-jr`, `type-null`).
- **Generation attribution and `enrichEntries` edge cases** ([pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L118-L154), [pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart#L274-L298), [pokemon_index_entry.dart](../../lib/src/3_domain/entities/pokemon_index_entry.dart#L93-L221)): Gen 7–9 Megas return Gen 6; cross-gen battle forms (`dialga-origin`, `palkia-origin`, `ursaluna-bloodmoon`, `greninja-ash`) miss overrides while lines 145-151 are no-ops; unrecognized future forms can self-mark `hasAlternateForms = true`; `PokemonIndexEntry.copyWith` cannot clear nullable fields; and `props` vs `summary` differ on raw vs effective parent fields.
- **English-only search and broken numeric prefix match in `PokemonIndexFilterHelper`** ([pokemon_index_filter_helper.dart](../../lib/src/3_domain/helpers/pokemon_index_filter_helper.dart#L129-L155)): Searching Italian form terms (`"archeo"`, `"gigamax"`, `"lavaggio"`) returns no results; `.contains(q)` on `formattedId`/`dexNumberDisplay` completely overrides `.startsWith(q)` (`'25'` matches `125`, `225`, `1025`).
- **Globally mutable `GameVersionMappings.canonicalVersions` and linear lookups** ([game_version_mappings.dart](../../lib/src/3_domain/helpers/game_version_mappings.dart#L55-L88)): Wrap in `List.unmodifiable` and precompute rank `Map`s for O(1) lookup.

### Presentation and Detail UI

- **Detail UI bugs and accessibility polish:**
  - `EvolutionChainWidget` calls `node.speciesName.capitalize()`, rendering `Mr-mime`, `Porygon-z`, and `Type-null` ([evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart#L271)).
  - `DetailStatsTab` returns a bare `Center` when `stats.length < 6`, missing `SliverOverlapInjector` inside `NestedScrollView` ([detail_stats_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_stats_tab.dart#L25-L27)).
  - `DetailHeader` clips `#001` vertically at 2.0× text scale ([detail_header.dart](../../lib/src/1_presentation/pages/detail/widgets/detail_header.dart#L95-L115)), and `SpriteBoxImage` passes empty URLs to `Image.network('')` and uses a fixed 48 dp error icon ([sprite_box_image.dart](../../lib/src/1_presentation/widgets/detail/sprite_box_image.dart#L19-L39)).
  - `DetailInfoTab` and `EvolutionChainWidget` `BlocProvider`s omit `ValueKey`s ([detail_info_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_info_tab.dart#L31-L32), [evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart#L37-L38)).
  - `CryPlayButton` stays tappable when `cryUrl.isEmpty`, and `DetailInfoTab` passes raw `pokemon.name` to its semantic label ([cry_play_button.dart](../../lib/src/1_presentation/widgets/detail/cry_play_button.dart#L70-L94), [detail_info_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_info_tab.dart#L131-L141)).
  - `DetailGameVersionSelector` uses `DropdownButton(isDense: true)`, shrinking the touch target below 48 dp and leaving the label unassociated for screen readers ([detail_game_version_selector.dart](../../lib/src/1_presentation/widgets/detail/detail_game_version_selector.dart#L60-L63)).
  - `_GameIndicesSection` shows an orphaned heading with blank space for all Gen 6–9 Pokémon and alternate forms ([detail_items_games_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_items_games_tab.dart#L255-L277)).
  - `SpriteGalleryWidget` reads `Theme.of(context)` instead of `Theme.of(dialogContext)` inside `showDialog` ([sprite_gallery_widget.dart](../../lib/src/1_presentation/widgets/detail/sprite_gallery_widget.dart#L96-L111)).
  - Duplicated screen-reader announcements (`Semantics` without `excludeSemantics: true`, or wrapping `SwitchListTile.adaptive`) in [alternate_forms_widget.dart](../../lib/src/1_presentation/widgets/detail/alternate_forms_widget.dart#L145-L151), [evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart#L273-L278), and [form_selection_bottom_sheet.dart](../../lib/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart#L105-L123).
  - `_DetailTabBar` clips Italian `"Statistiche"` on 320–390 dp screens due to default 16 dp tab padding ([detail_page.dart](../../lib/src/1_presentation/pages/detail/detail_page.dart#L342-L355)).
- **Core pages, routing, and accessibility polish:**
  - `PokedexBrowsePage` `CustomScrollView` needs `AlwaysScrollableScrollPhysics()` so pull-to-refresh works when filtered results fit the viewport ([pokedex_browse_page.dart](../../lib/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart#L247-L261)).
  - `HomePageProvider` ignores `?query=` updates if `/` is already mounted ([\_bloc.dart](../../lib/src/1_presentation/pages/home/_bloc.dart#L20), [home_page.dart](../../lib/src/1_presentation/pages/home/home_page.dart#L29)).
  - Two-slash deep links (`pokefinder://pokemon/<id>`) miss the `/pokemon/:nameOrId` route; adding a `redirect` in [app_router.dart](../../lib/src/1_presentation/router/app_router.dart#L20-L115) handles stripped slashes gracefully.
  - `SettingsPage` section headings sit 0 dp below every `Divider(height: 1)` ([settings_page.dart](../../lib/src/1_presentation/pages/settings/settings_page.dart#L120-L251)).
  - `TeamsListPage` FAB overlaps the final team card's overflow menu; add bottom list padding ([teams_list_page.dart](../../lib/src/1_presentation/pages/teams/teams_list_page.dart#L81-L83)).
  - `RouteErrorPage` has an unused `rawParam`, lacks `excludeFromSemantics: true` on its illustration, can overlap on short landscape screens, and its "Go to Home" button pops instead of going home ([route_error_page.dart](../../lib/src/1_presentation/pages/route_error/route_error_page.dart#L13-L47)).
  - `StartupErrorApp` omits `AppPalette.lightTheme`/`darkTheme` and `StartupErrorPage` is non-scrollable ([startup_error_page.dart](../../lib/src/1_presentation/pages/startup_error/startup_error_page.dart#L14-L72)).
  - `PokedexFilterBottomSheet` gives no visible loading indicator inside the modal while type IDs fetch ([pokedex_filter_bottom_sheet.dart](../../lib/src/1_presentation/widgets/pokedex/pokedex_filter_bottom_sheet.dart#L230-L238)).
  - Accessibility and scaling issues: `InputChip(materialTapTargetSize: shrinkWrap)`, fixed 150 dp shelf height, and unlabeled `Image.network` in [recent_history_shelf.dart](../../lib/src/1_presentation/widgets/home/recent_history_shelf.dart#L71-L185); unlabeled `Image.network` in [team_detail_page.dart](../../lib/src/1_presentation/pages/teams/team_detail_page.dart#L265); unlabeled progress bars and missing min/max gap in [comparison_stats.dart](../../lib/src/1_presentation/pages/comparison/widgets/comparison_stats.dart#L82-L113); low-contrast `colorScheme.outline` small text and fixed 24 dp chip container in [pokemon_card.dart](../../lib/src/1_presentation/widgets/pokedex/pokemon_card.dart#L117-L221).

### Localization, Platform, Tooling, and Tests

- **ARB hygiene and Italian copy** ([app_en.arb](../../lib/l10n/app_en.arb#L1), [app_it.arb](../../lib/l10n/app_it.arb#L1), [locations_db.dart](../../lib/l10n/locations_db.dart#L1), [translation_helper.dart](../../lib/l10n/translation_helper.dart#L235-L249)): Remove UTF-8 BOM from both ARB files and `locations_db.dart`; remove 3 unused ARB keys (`rarity`, `genus`, `abilityDetail`); fix Italian copy (`teamNameHint: "Es. Partenza Kanto"` -> `"Es. Starter di Kanto"`, align `"Tutor"`/`"Esperto"`, `"Lvl"`/`"Liv."`, `"Forma Default"`, `"Leggende: Arceus"`, `"Galleria delle sprite"`, `"🌍 Forme regionali"`); fix the orphaned doc comment and add `.toLowerCase().trim()` on `translateGeneration` and `translateHabitat`.
- **Android & iOS config hygiene** ([build.gradle](../../android/app/build.gradle#L48-L92), [build.gradle](../../android/build.gradle#L7-L28), [gradle.properties](../../android/gradle.properties#L3), [AndroidManifest.xml](../../android/app/src/main/AndroidManifest.xml#L48-L53), [Debug.xcconfig](../../ios/Flutter/Debug.xcconfig#L1)): Enable Android R8 shrinking (`minifyEnabled`/`shrinkResources` with verified keep rules); add Android `<queries>` for `https` (`url_launcher`); remove duplicate AGP classpath, deprecated `buildDir`, `android.enableJetifier=true`, and boilerplate `// TODO`; align iOS per-flavor Pods xcconfig includes and `Runner.xcscheme` pre-action.
- **Static analysis, dependencies, and scripts** ([analysis_options.yaml](../../analysis_options.yaml#L1-L10), [pubspec.yaml](../../pubspec.yaml#L15-L61), [post_build.dart](../../scripts/post_build.dart#L60-L85), [coverage.sh](../../scripts/coverage.sh#L10-L22), [generate_canonical_table.dart](../../scripts/generate_canonical_table.dart#L6-L15), [sync-ai-docs.sh](../../scripts/sync-ai-docs.sh#L14-L36), [.gitignore](../../.gitignore#L1-L70)):
  - Enable `strict-casts`, `strict-inference`, `strict-raw-types`, `unawaited_futures`, `discarded_futures`, `cancel_subscriptions`, `close_sinks`, and `avoid_dynamic_calls` in `analysis_options.yaml`.
  - Replace `intl: any` with a bounded constraint (`^0.20.0`), remove `flutter_spinkit`, and tighten stale lower bounds (`build_runner`, `json_serializable`, `hive_ce`, `meta`).
  - `post_build.dart` leaves an orphaned local tag if `git push` fails and checks tags with glob-based `git tag --list`.
  - `coverage.sh` lacks `LC_ALL=C` (risking comma-decimal failures on Italian locales), rounds before threshold comparison, and mixes generated files into the ratio.
  - `generate_canonical_table.dart` skips HTTP status checks and `try/finally` on `HttpClient.close()`.
  - `sync-ai-docs.sh` exits `0` on frontmatter mismatch and cites `./scripts/sync-ai-docs.sh`; `verify.sh` checks `lib test scripts` while CI checks `.`; `.gitignore` has CRLF line endings; [logging_policy.md](../../docs/logging_policy.md#L32) cites `static const _prefix` instead of top-level `const _prefix`.
- **Test organization and targeted coverage gaps:**
  - Realign undocumented `test/unit/` (4 domain tests + 1 widget test), `test/presentation/`, and `test/bootstrap/` with `flutter-project-conventions.md` (`test/domain/`, `test/application/`, `test/repository/`, `test/widget/`, `test/integration/`), and move [evolution_chain_parser_test.dart](../../test/domain/evolution_chain_parser_test.dart) to `test/repository/`.
  - Remove duplicate `_InMemoryStorage` classes in [language_cubit_test.dart](../../test/application/language_cubit_test.dart#L12-L29) and [critical_journeys_test.dart](../../test/integration/critical_journeys_test.dart#L36-L53) and reuse [in_memory_hydrated_storage.dart](../../test/helpers/in_memory_hydrated_storage.dart).
  - Add missing tests where coverage is currently `0%` or defective: `PokemonRepositoryImpl.getAbilityDetail` (`0.0%` coverage on [raw_ability_detail.dart](../../lib/src/4_repository/models/raw_ability_detail/raw_ability_detail.dart)), `DetailItemsGamesTab`, `DetailStatsTab`, `CryPlayButton` widget interactions, `PokedexFilters`, `EvolutionChain` / `DamageClass.fromApiName`, `game_version_mappings_test.dart:24` (calls `versionGroupFor` instead of `versionsForGroup`), `stat_calculator_test.dart` (repeats production formula instead of fixed expected numbers), `preferences_cubit_test.dart` (discards `clearCache()` return value), `pokemon_detail_bloc_test.dart:526-561` & `detail_game_version_cubit_test.dart:24-52` & `favorites_cubit_test.dart:76` & `teams_cubit_test.dart:30-35`, `detail_preferences_test.dart:167-168` (unregisters `CryAudioController` without restore), `post_build_test.dart` (invokes global `dart` instead of `Platform.resolvedExecutable`), and `critical_journeys_test.dart` (replaces ~9 s of `Future.delayed` sleeps, drops `warnIfMissed: false`, adds rc2 flows).

## Improvements and Dead Code Cleanup

- **Dead code with zero callers in `lib/`:**
  - [bold_label_value.dart](../../lib/src/1_presentation/widgets/detail/bold_label_value.dart) (superseded by `LabelValueRow`)
  - [extensions.dart](../../lib/src/1_presentation/extensions/extensions.dart) and [entities.dart](../../lib/src/3_domain/entities/entities.dart)
  - Unused parameters/fields/getters: `FormSelectionBottomSheet.textColor`, `_EvolutionStepRow.fromNode`, `RouteErrorPage.rawParam`, `TypeMatchupGroups.isEmpty`, `PokemonIndexEntry.customDisplayName`, `Language.description`, `EvolutionNode.speciesUrl`, `String.capitalizeWords()`, `PokemonTeam.canAdd`, unused `presentation.dart` exports (`about_page.dart`, `route_error_page.dart`), no-op `ConstrainedBox(maxWidth: 500)` in `RecentHistoryShelf`, and stale `cSpell.words` (`usecase`, `usecases`) in [settings.json](../../.vscode/settings.json#L13-L14).
- **Performance and memory efficiency:**
  - Switch `DetailItemsGamesTab` encounters from eager `Column` to `SliverList.builder` and move `_GameIndicesSection` outside version-selection rebuilds ([detail_items_games_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_items_games_tab.dart#L41-L191)).
  - Narrow `BlocBuilder<DetailMovesCubit, DetailMovesState>` in [detail_moves_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_moves_tab.dart#L58-L126) and move `RecentHistoryShelf` outside `BlocBuilder<HomeBloc, HomeBlocState>` in [home_page.dart](../../lib/src/1_presentation/pages/home/home_page.dart#L93-L145).
  - Replace `MediaQuery.of(context)` with `MediaQuery.sizeOf` / `viewInsetsOf` in [poke_text_field.dart](../../lib/src/1_presentation/widgets/home/poke_text_field.dart#L88) and [add_to_team_sheet.dart](../../lib/src/1_presentation/pages/teams/add_to_team_sheet.dart#L121), and avoid linear scans per suggestion in `PokeTextField` and per-entry `types.toSet()` allocations in [pokemon_index_filter_helper.dart](../../lib/src/3_domain/helpers/pokemon_index_filter_helper.dart#L96).
  - Consider `LazyBox<String>` in `HiveLocalStorage` (to avoid holding ~15–30 MB of cached JSON in RAM and re-encoding UTF-8 in `getByteSize()`), add a 24 h TTL + parallel catalog fetch in [pokemon_repository_impl.dart](../../lib/src/4_repository/repositories/pokemon_repository_impl.dart#L26-L48), and register `@disposeMethod` callbacks for `getIt` singletons.
- **Consistency and modularity:**
  - Reuse `TypeMatchupChart.battleTypes` instead of `PokedexFilterBottomSheet._standardTypes`, align `FavoritesPage` and `PokedexBrowsePage` grid breakpoints/aspect ratios, reuse `EmptyStateView`/`SurfaceCard`/`SectionTitle`/`FailureRetryCard` across `TeamDetailPage`, `AboutPage`, and the three detail bottom sheets, and remove redundant 48×48 `SizedBox` wrappers around Material 3 `IconButton`s in `TeamDetailPage` and `TeamSummarySection`.
  - Narrow unnecessary imports in `2_application/` (`package:flutter_bloc/flutter_bloc.dart` -> `package:bloc/bloc.dart` in 5 cubits; `material_ui` -> `dart:ui` in `LanguageCubit`), deduplicate `PokemonFormDetailsCubit.load()`, make `SpriteVariant.isShiny` exhaustive, and precompile one `\s+` regex in `TextNormalizer`.
  - Four hand-written files exceed the ~400-line guideline: [pokemon_repository_impl.dart](../../lib/src/4_repository/repositories/pokemon_repository_impl.dart) (537), [pokemon_form_classifier.dart](../../lib/src/3_domain/helpers/pokemon_form_classifier.dart) (434), [evolution_chain_widget.dart](../../lib/src/1_presentation/widgets/detail/evolution_chain_widget.dart) (408), and [detail_info_tab.dart](../../lib/src/1_presentation/pages/detail/tabs/detail_info_tab.dart) (406).

## Suggested Remediation Order

1. **Track 1 — Runtime reliability & data safety:** HydratedCubit safe `fromJson`, Hive corruption recovery & LRU fixes, `JustAudioCryController` `errorStream`/loading fix, nullable `Cries.latest`, `DioApiClient` error unwrapping, and Bloc/Cubit concurrency guards (`PreferencesCubit`, `PokemonListCubit`, `LoadCubit`, `PokedexBloc`, `HomeBloc`).
2. **Track 2 — Core Pokémon & UI bug fixes:** Evolution chain suffix routing + Stage 3 recursion, shiny official artwork in `DetailHeader`, `-mega-z` + vestigial `-mega` + multi-variant form classifier fixes, `SpriteGalleryHelper` fix, SnackBar `persist: false` + safe context handling, Pokédex search listener fix, `FormSelectionBottomSheet` live state, bottom-sheet/AppBar overflow fixes, and Italian localization fixes.
3. **Track 3 — Release, privacy, CI, static analysis & test hygiene:** Android `prod` signing guard + R8, iOS flavor display name + Italian localization + macOS CI check, logging privacy & `release_hardening_test.dart`, Journey 7 + `TestAppCubits` storage isolation, `getAbilityDetail` & missing tests, `flutter_spinkit` removal, dead code removal, `coverage.sh` filtering, and `analysis_options.yaml` tightening.

## Verified Clean (Notable Strengths)

- **Clean layer boundaries:** Zero Flutter imports in `3_domain/`; zero `getIt` calls in `2_application/` or `1_presentation/` outside `presentation_bloc_factory.dart` and `main.dart`; zero `package:flutter/material.dart` leftovers (`material_ui` migration is 100% consistent).
- **Complete `Equatable` equality:** Every `Equatable` entity, state, and event across `3_domain/` and `2_application/` includes all fields in `props`.
- **Storage isolation:** Durable user state (`HydratedStorage` in documents directory) is strictly isolated from disposable API cache (`HiveLocalStorage` in temporary directory).
- **Correct core domain math & security baselines:** All 324 type matchups, Level-100 stat formulas, route/share-link parsers, Android permissions (`INTERNET` only, no cleartext traffic), iOS privacy keys, and `DetailPage` `listenWhen` guards for cry autoplay and history recording were verified clean.
- **Zero drift in docs & codegen:** Generated `*.g.dart`, `bootstrap.config.dart`, `app_localizations*.dart`, and generated AI docs match their sources cleanly, with 401/401 ARB parity and sorted `const` translation databases.
