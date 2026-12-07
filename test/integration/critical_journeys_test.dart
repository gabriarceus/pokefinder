import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart' hide test;
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/bootstrap.dart';
import 'package:pokefinder/main.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/detail_page.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/failure.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/detail_header.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/detail_tab_scroll_view.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart';
import 'package:pokefinder/src/1_presentation/pages/home/home_page.dart';
import 'package:pokefinder/src/1_presentation/pages/route_error/route_error_page.dart';
import 'package:pokefinder/src/1_presentation/router/app_router.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/alternate_forms_widget.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/move_detail_bottom_sheet.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/entities/damage_class.dart';
import 'package:pokefinder/src/3_domain/entities/language.dart';
import 'package:pokefinder/src/3_domain/entities/move_detail.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_index_entry.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_type.dart';
import 'package:pokefinder/src/3_domain/failures/pokemon_failure.dart';
import 'package:pokefinder/src/3_domain/repositories/i_pokemon_repository.dart';
import 'package:pokefinder/src/3_domain/value_objects/pokemon_name.dart';

import '../fixtures/pokemon_fixture.dart';
import '../helpers/in_memory_hydrated_storage.dart';

class _MockPokemonRepository extends Mock implements IPokemonRepository {}

const _megaForm = PokemonForm(
  name: 'venusaur-mega',
  url: 'https://pokeapi.co/api/v2/pokemon-form/10033/',
);

final _megaPokemon = buildPokemon(
  id: 10033,
  name: 'venusaur-mega',
  type1: PokemonType.grass,
  type2: PokemonType.poison,
  sprite: 'mega.png',
  speciesName: 'venusaur',
  weight: 1555,
  height: 24,
);

const _tackleMoveDetail = MoveDetail(
  id: 33,
  name: 'tackle',
  accuracy: 100,
  power: 40,
  pp: 35,
  type: PokemonType.normal,
  damageClass: DamageClass.physical,
  flavorTexts: {
    'en': 'A physical attack in which the user charges and slams.',
    'it': 'Chi la usa carica e colpisce il bersaglio.',
  },
);

void main() {
  setUpAll(() {
    registerFallbackValue(PokemonName('pikachu'));
  });

  late _MockPokemonRepository repository;
  late InMemoryHydratedStorage storage;

  setUp(() async {
    storage = InMemoryHydratedStorage();
    HydratedBloc.storage = storage;

    await configureDependencies(Environment.dev);

    repository = _MockPokemonRepository();
    if (getIt.isRegistered<IPokemonRepository>()) {
      getIt.unregister<IPokemonRepository>();
    }
    getIt.registerSingleton<IPokemonRepository>(repository);

    // Default stubs
    when(() => repository.getPokemonIndex()).thenAnswer(
      (_) async => const Right((
        entries: [
          PokemonIndexEntry(id: 25, name: 'pikachu', detailUrl: ''),
          PokemonIndexEntry(id: 1, name: 'bulbasaur', detailUrl: ''),
          PokemonIndexEntry(id: 3, name: 'venusaur', detailUrl: ''),
        ],
        isStale: false,
      )),
    );
    when(
      () => repository.getEncounters(any()),
    ).thenAnswer((_) async => const Right([]));
    when(
      () => repository.getFormDetails(any()),
    ).thenAnswer((_) async => left(const NetworkUnavailableFailure()));
    when(
      () => repository.getPokemonSpecies(any()),
    ).thenAnswer((_) async => left(const NetworkUnavailableFailure()));
    when(
      () => repository.getEvolutionChain(any()),
    ).thenAnswer((_) async => left(const NetworkUnavailableFailure()));
    when(
      () => repository.clearCache(),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => repository.getCacheSize(),
    ).thenAnswer((_) async => const Right(1024));
  });

  /// Drives frames until the tree is quiet.
  ///
  /// `pumpAndSettle` cannot be used once the detail screen is on the stack: it
  /// keeps an indeterminate `CircularProgressIndicator` mounted, so a frame is
  /// always scheduled and `pumpAndSettle` never returns. This pumps a bounded
  /// number of frames instead; the mocked repository and image futures resolve
  /// through microtasks, so no real-time sleep is needed.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (!tester.binding.hasScheduledFrame) {
        await tester.pump();
        if (!tester.binding.hasScheduledFrame) break;
      }
    }
  }

  Future<void> pumpAppWithRouter(
    WidgetTester tester, {
    String initialLocation = '/',
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await mockNetworkImagesFor(() async {
      final router = createAppRouter(initialLocation: initialLocation);
      await tester.pumpWidget(MyApp(router: router));
      await settle(tester);
    });
  }

  group('Journey 1: Valid search -> detail navigation', () {
    testWidgets('searches for valid pokemon and displays full detail view', (
      tester,
    ) async {
      final pikachu = buildPokemon(
        id: 25,
        name: 'pikachu',
        type1: PokemonType.electric,
      );
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(pikachu));

      await pumpAppWithRouter(tester, initialLocation: AppRoutes.home);

      expect(find.byType(HomePage), findsOneWidget);

      // Enter search query
      final textFieldFinder = find.byType(TextField);
      await tester.enterText(textFieldFinder, 'pikachu');
      await settle(tester);

      // Submit from the keyboard, as a user would: the autocomplete overlay
      // otherwise covers the Search button and would swallow its tap.
      await mockNetworkImagesFor(() async {
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await settle(tester);
      });

      // Verify navigation to Detail page
      expect(find.byType(PokemonDetailPage), findsOneWidget);
      expect(find.text('Pikachu'), findsOneWidget);
      expect(find.text('#025'), findsOneWidget);
      expect(
        getIt<RecentHistoryCubit>().state.recentSearches,
        contains('pikachu'),
      );
    });
  });

  group('Journey 2: Unknown Pokémon -> not found -> edit/retry', () {
    testWidgets(
      'not found failure displays recovery UI and allows edit search back to home',
      (tester) async {
        when(
          () => repository.getPokemon(any()),
        ).thenAnswer((_) async => Left(PokemonNotFoundFailure()));

        await pumpAppWithRouter(tester, initialLocation: AppRoutes.home);

        // Enter unknown Pokémon in search and submit
        await tester.enterText(find.byType(TextField), 'missingno');
        await settle(tester);

        final searchButtonFinder = find.widgetWithText(FilledButton, 'Search');
        await mockNetworkImagesFor(() async {
          await tester.tap(searchButtonFinder);
          await settle(tester);
        });

        // Verify not found failure page is rendered
        expect(find.byType(DetailFailure), findsOneWidget);
        expect(find.text('Pokémon not found.'), findsOneWidget);
        expect(find.byIcon(Icons.search_off_rounded), findsOneWidget);

        // Tap Edit Search
        final editSearchBtn = find.widgetWithText(
          OutlinedButton,
          'Edit Search',
        );
        expect(editSearchBtn, findsOneWidget);
        await tester.tap(editSearchBtn);
        await settle(tester);

        // Verifies return to HomePage with query preserved in text controller
        expect(find.byType(HomePage), findsOneWidget);
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, 'missingno');
        expect(getIt<RecentHistoryCubit>().state.recentSearches, isEmpty);
      },
    );

    testWidgets('not found failure allows retrying fetch directly', (
      tester,
    ) async {
      var callCount = 0;
      final pokemon = buildPokemon(id: 25, name: 'pikachu');
      when(() => repository.getPokemon(any())).thenAnswer((_) async {
        callCount++;
        return callCount == 1 ? Left(PokemonNotFoundFailure()) : Right(pokemon);
      });

      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('pikachu'),
      );

      expect(find.byType(DetailFailure), findsOneWidget);

      // Tap Retry
      final retryBtn = find.widgetWithText(FilledButton, 'Retry');
      expect(retryBtn, findsOneWidget);
      await mockNetworkImagesFor(() async {
        await tester.tap(retryBtn);
        await settle(tester);
      });

      // Verifies successful recovery on retry
      expect(find.byType(PokemonDetailPage), findsOneWidget);
      expect(find.text('Pikachu'), findsOneWidget);
    });
  });

  group('Journey 3: Offline cached Pokémon inspection', () {
    testWidgets('displays cached Pokémon with stale indicator when offline', (
      tester,
    ) async {
      final cachedBulbasaur = buildPokemon(
        id: 1,
        name: 'bulbasaur',
        isStale: true,
      );
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(cachedBulbasaur));

      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('bulbasaur'),
      );

      expect(find.byType(PokemonDetailPage), findsOneWidget);
      expect(find.text('Bulbasaur'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);
    });

    testWidgets(
      'displays offline error state when uncached Pokémon is searched offline',
      (tester) async {
        when(
          () => repository.getPokemon(any()),
        ).thenAnswer((_) async => const Left(NetworkUnavailableFailure()));

        await pumpAppWithRouter(
          tester,
          initialLocation: AppRoutes.pokemon('mew'),
        );

        expect(find.byType(DetailFailure), findsOneWidget);
        expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
        expect(
          find.text('No internet connection. Please check your network.'),
          findsOneWidget,
        );
        expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
      },
    );
  });

  group('Journey 4: Direct /pokemon/:nameOrId route navigation', () {
    testWidgets('direct route with name resolves to Detail', (tester) async {
      final bulbasaur = buildPokemon(id: 1, name: 'bulbasaur');
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(bulbasaur));

      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('bulbasaur'),
      );

      expect(find.byType(PokemonDetailPage), findsOneWidget);
      expect(find.text('Bulbasaur'), findsOneWidget);
    });

    testWidgets('direct route with numeric ID resolves to Detail', (
      tester,
    ) async {
      final pikachu = buildPokemon(id: 25, name: 'pikachu');
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(pikachu));

      await pumpAppWithRouter(tester, initialLocation: AppRoutes.pokemon('25'));

      expect(find.byType(PokemonDetailPage), findsOneWidget);
      expect(find.text('Pikachu'), findsOneWidget);
    });

    testWidgets(
      'direct route with malformed id renders RouteErrorPage and returns home',
      (tester) async {
        await pumpAppWithRouter(
          tester,
          initialLocation: AppRoutes.pokemon('invalid!name'),
        );

        expect(find.byType(RouteErrorPage), findsOneWidget);

        final returnHomeBtn = find.widgetWithText(FilledButton, 'Go to Home');
        expect(returnHomeBtn, findsOneWidget);
        await tester.tap(returnHomeBtn);
        await settle(tester);

        expect(find.byType(HomePage), findsOneWidget);
      },
    );
  });

  group('Journey 5: Alternate form selection and rollback on failure', () {
    testWidgets('inline form failure keeps detail and offers a working retry', (
      tester,
    ) async {
      final venusaur = buildPokemon(
        id: 3,
        name: 'venusaur',
        forms: [
          const PokemonForm(name: 'venusaur', url: 'form/3/'),
          _megaForm,
        ],
      );
      var attempts = 0;
      when(() => repository.getPokemon(any())).thenAnswer((invocation) async {
        final name = invocation.positionalArguments.first as PokemonName;
        if (name.rightOrCrash() != _megaForm.name) return Right(venusaur);
        attempts++;
        return attempts == 1
            ? const Left(NetworkUnavailableFailure())
            : Right(_megaPokemon);
      });
      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('venusaur'),
      );
      final megaCard = find.descendant(
        of: find.byType(AlternateFormsWidget),
        matching: find.text('Mega Venusaur'),
      );
      await tester.scrollUntilVisible(
        megaCard,
        200,
        scrollable: find
            .descendant(
              of: find.byType(DetailTabScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(megaCard);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(FormSelectionBottomSheet), findsNothing);
      expect(find.text('Venusaur'), findsWidgets);
      final retry = find.widgetWithText(SnackBarAction, 'Retry');
      expect(retry, findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);
      await mockNetworkImagesFor(() async {
        await tester.tap(retry);
        await settle(tester);
      });
      expect(attempts, 2);
      expect(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.text('Mega Venusaur'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('retry after leaving the screen never touches stale context', (
      tester,
    ) async {
      final venusaur = buildPokemon(
        id: 3,
        name: 'venusaur',
        forms: [
          const PokemonForm(name: 'venusaur', url: 'form/3/'),
          _megaForm,
        ],
      );
      when(() => repository.getPokemon(any())).thenAnswer((invocation) async {
        final name = invocation.positionalArguments.first as PokemonName;
        if (name.rightOrCrash() != _megaForm.name) return Right(venusaur);
        return const Left(NetworkUnavailableFailure());
      });
      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('venusaur'),
      );
      final megaCard = find.descendant(
        of: find.byType(AlternateFormsWidget),
        matching: find.text('Mega Venusaur'),
      );
      await tester.scrollUntilVisible(
        megaCard,
        200,
        scrollable: find
            .descendant(
              of: find.byType(DetailTabScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(megaCard);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final retry = find.widgetWithText(SnackBarAction, 'Retry');
      expect(retry, findsOneWidget);

      // Leave the detail screen while the action snackbar is still visible.
      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.byType(PokemonDetailPage), findsNothing);

      await tester.tap(retry);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('selects alternate form successfully', (tester) async {
      final venusaur = buildPokemon(
        id: 3,
        name: 'venusaur',
        forms: [
          const PokemonForm(name: 'venusaur', url: 'form/3/'),
          _megaForm,
        ],
      );
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(venusaur));
      when(
        () => repository.getPokemon(
          any(
            that: predicate<PokemonName>(
              (name) => name.rightOrCrash() == _megaForm.name,
            ),
          ),
        ),
      ).thenAnswer((_) async => Right(_megaPokemon));

      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('venusaur'),
      );

      // The button lives far down a lazily built sliver list, so scroll to it.
      final formsButton = find.widgetWithText(
        FilledButton,
        'Select Form & Appearance',
      );
      await tester.scrollUntilVisible(
        formsButton,
        200,
        scrollable: find
            .descendant(
              of: find.byType(DetailTabScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(formsButton, findsOneWidget);
      await tester.tap(formsButton);
      await settle(tester);

      expect(find.byType(FormSelectionBottomSheet), findsOneWidget);

      // Select mega form
      final megaTile = find.descendant(
        of: find.byType(FormSelectionBottomSheet),
        matching: find.widgetWithText(InkWell, 'Mega Venusaur'),
      );
      expect(megaTile, findsOneWidget);
      await mockNetworkImagesFor(() async {
        await tester.tap(megaTile);
        await settle(tester);
      });

      // Detail header now reflects the selected form name
      expect(
        find.descendant(
          of: find.byType(DetailHeader),
          matching: find.text('Mega Venusaur'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('rolls back and shows failure message on form load error', (
      tester,
    ) async {
      final venusaur = buildPokemon(
        id: 3,
        name: 'venusaur',
        forms: [
          const PokemonForm(name: 'venusaur', url: 'form/3/'),
          _megaForm,
        ],
      );
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(venusaur));
      when(
        () => repository.getPokemon(
          any(
            that: predicate<PokemonName>(
              (name) => name.rightOrCrash() == _megaForm.name,
            ),
          ),
        ),
      ).thenAnswer((_) async => const Left(UnexpectedFailure('Form failed')));

      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('venusaur'),
      );

      final formsButton = find.widgetWithText(
        FilledButton,
        'Select Form & Appearance',
      );
      await tester.scrollUntilVisible(
        formsButton,
        200,
        scrollable: find
            .descendant(
              of: find.byType(DetailTabScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(formsButton, findsOneWidget);
      await tester.tap(formsButton);
      await settle(tester);

      final megaTile = find.descendant(
        of: find.byType(FormSelectionBottomSheet),
        matching: find.widgetWithText(InkWell, 'Mega Venusaur'),
      );
      await tester.tap(megaTile);
      await settle(tester);

      // Verifies failure notice and dismiss action are displayed in bottom sheet
      final dismissFinder = find.text('Cancel');
      expect(dismissFinder, findsOneWidget);
      expect(find.text('Venusaur'), findsWidgets);

      // Triggers dismiss action and verifies failure notice is dismissed
      await tester.tap(dismissFinder);
      await settle(tester);
      expect(find.text('Cancel'), findsNothing);
    });
  });

  group('Journey 6: Move detail success and failure', () {
    testWidgets('opens move detail bottom sheet with full move info', (
      tester,
    ) async {
      final bulbasaur = buildPokemon(
        id: 1,
        name: 'bulbasaur',
        moves: const [
          PokemonMove(
            name: 'tackle',
            levelLearnedAt: 1,
            learnMethod: 'level-up',
            versionGroup: 'red-blue',
          ),
        ],
      );
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(bulbasaur));
      when(
        () => repository.getMoveDetail('tackle'),
      ).thenAnswer((_) async => const Right(_tackleMoveDetail));

      await pumpAppWithRouter(
        tester,
        initialLocation: AppRoutes.pokemon('bulbasaur'),
      );

      // Switch to Moves tab
      final movesTab = find.text('Moves');
      expect(movesTab, findsOneWidget);
      await tester.tap(movesTab);
      await settle(tester);

      // Tap Tackle move
      final tackleCard = find.widgetWithText(ListTile, 'Tackle');
      expect(tackleCard, findsOneWidget);
      await tester.tap(tackleCard);
      await settle(tester);

      expect(find.byType(MoveDetailBottomSheet), findsOneWidget);
      expect(find.text('Power'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('35'), findsOneWidget);
    });

    testWidgets(
      'move detail failure shows retry button and succeeds on retry',
      (tester) async {
        final bulbasaur = buildPokemon(
          id: 1,
          name: 'bulbasaur',
          moves: const [
            PokemonMove(
              name: 'tackle',
              levelLearnedAt: 1,
              learnMethod: 'level-up',
              versionGroup: 'red-blue',
            ),
          ],
        );
        when(
          () => repository.getPokemon(any()),
        ).thenAnswer((_) async => Right(bulbasaur));

        var moveCalls = 0;
        when(() => repository.getMoveDetail('tackle')).thenAnswer((_) async {
          moveCalls++;
          return moveCalls == 1
              ? const Left(NetworkUnavailableFailure())
              : const Right(_tackleMoveDetail);
        });

        await pumpAppWithRouter(
          tester,
          initialLocation: AppRoutes.pokemon('bulbasaur'),
        );

        await tester.tap(find.text('Moves'));
        await settle(tester);

        await tester.tap(find.widgetWithText(ListTile, 'Tackle'));
        await settle(tester);

        // Verify failure state in sheet
        expect(
          find.text('No internet connection. Please check your network.'),
          findsOneWidget,
        );

        // Tap Retry
        final retryBtn = find.widgetWithText(TextButton, 'Retry');
        expect(retryBtn, findsOneWidget);
        await tester.tap(retryBtn);
        await settle(tester);

        // Verifies recovery
        expect(find.text('Power'), findsOneWidget);
        expect(find.text('40'), findsOneWidget);
      },
    );
  });

  group('Journey 7: Language persistence across restart', () {
    testWidgets('updates UI language and persists across application restart', (
      tester,
    ) async {
      // O13/B4: the language control moved from the drawer to Settings and is
      // a single segmented button.
      await pumpAppWithRouter(tester, initialLocation: AppRoutes.settings);

      expect(find.text('Settings'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Language'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Italiano'));
      await settle(tester);

      // Verifies settings page is now in Italian
      expect(find.text('Impostazioni'), findsOneWidget);

      final previousCubit = getIt<LanguageCubit>();
      expect(previousCubit.state.languageId, Language.italian.id);

      // Simulate a cold start: rebuild the object graph while keeping the same
      // hydrated storage, so a fresh LanguageCubit must read the persisted id.
      await configureDependencies(Environment.dev);
      expect(identical(HydratedBloc.storage, storage), isTrue);
      final freshCubit = getIt<LanguageCubit>();
      expect(identical(previousCubit, freshCubit), isFalse);
      expect(freshCubit.state.languageId, Language.italian.id);

      // Mount a brand-new router and widget tree on the fresh graph.
      await mockNetworkImagesFor(() async {
        final freshRouter = createAppRouter(
          initialLocation: AppRoutes.settings,
        );
        await tester.pumpWidget(MyApp(router: freshRouter));
        await settle(tester);
      });

      // Verifies language choice persisted into the fresh app instance
      expect(find.text('Impostazioni'), findsOneWidget);
      expect(getIt<LanguageCubit>().state.languageId, Language.italian.id);
    });
  });

  group('Journey 8: Cache clear success', () {
    testWidgets('clearing cache successfully shows confirmation snackbar', (
      tester,
    ) async {
      when(
        () => repository.clearCache(),
      ).thenAnswer((_) async => const Right(unit));

      // B4: cache clearing moved from the drawer to Settings.
      await pumpAppWithRouter(tester, initialLocation: AppRoutes.settings);

      await tester.scrollUntilVisible(
        find.text('Clear cache'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      final clearButton = find.widgetWithText(FilledButton, 'Clear');
      await tester.ensureVisible(clearButton);
      await tester.pump();
      await tester.tap(clearButton);
      await settle(tester);

      expect(
        find.text(
          'Are you sure you want to clear the cache? Downloaded data and images will need to be reloaded.',
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Clear'),
        ),
      );
      await settle(tester);

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Cache cleared successfully'), findsOneWidget);
      verify(() => repository.clearCache()).called(1);
    });
  });

  group('Journey 9: Shared deep link opens detail', () {
    testWidgets('pokefinder://pokemon/pikachu opens the detail route', (
      tester,
    ) async {
      final pikachu = buildPokemon(
        id: 25,
        name: 'pikachu',
        type1: PokemonType.electric,
      );
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) async => Right(pikachu));

      await pumpAppWithRouter(
        tester,
        initialLocation: 'pokefinder://pokemon/pikachu',
      );

      expect(find.byType(PokemonDetailPage), findsOneWidget);
      expect(find.text('Pikachu'), findsOneWidget);
      expect(find.text('#025'), findsOneWidget);
    });
  });
}
