import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:injectable/injectable.dart' hide test;
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/bootstrap.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/detail_page.dart';
import 'package:pokefinder/src/1_presentation/pages/comparison/comparison_page.dart';
import 'package:pokefinder/src/1_presentation/pages/favorites/favorites_page.dart';
import 'package:pokefinder/src/1_presentation/pages/home/home_page.dart';
import 'package:pokefinder/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart';
import 'package:pokefinder/src/1_presentation/pages/route_error/route_error_page.dart';
import 'package:pokefinder/src/1_presentation/pages/settings/settings_page.dart';
import 'package:pokefinder/src/1_presentation/pages/teams/team_detail_page.dart';
import 'package:pokefinder/src/1_presentation/pages/teams/teams_list_page.dart';
import 'package:pokefinder/src/1_presentation/router/app_router.dart';
import 'package:pokefinder/src/1_presentation/router/app_routes.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import 'package:pokefinder/src/4_repository/repositories/mock_pokemon_repository.dart';
import '../helpers/in_memory_hydrated_storage.dart';
import '../helpers/pump_app.dart';
import '../fixtures/pokemon_fixture.dart';

class _RequestedPokemonRepository extends MockPokemonRepository {
  @override
  Future<Either<PokemonFailure, Pokemon>> getPokemon(String nameOrId) async {
    final value = parsePokemonRouteParam(nameOrId)!;
    return right(
      buildPokemon(
        id: value == 'pikachu' ? 25 : 1,
        name: value,
        sprite: '',
        cry: '',
        type1: value == 'pikachu' ? PokemonType.electric : PokemonType.grass,
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    ensureHydratedStorage();
    await configureDependencies(Environment.dev);
    // O11: the repository is injected directly instead of relying on a
    // flavor-provided mock, so the graph never reaches the network.
    await getIt.unregister<IPokemonRepository>();
    getIt.registerSingleton<IPokemonRepository>(MockPokemonRepository());
  });

  /// Lets the mocked image requests complete, then drives frames until the
  /// tree is quiet.
  ///
  /// `pumpAndSettle` cannot be used on the detail screen: it keeps an
  /// indeterminate `CircularProgressIndicator` mounted, so a frame is always
  /// scheduled and `pumpAndSettle` never returns. This pumps a bounded
  /// number of frames instead.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    for (var i = 0; i < 40; i++) {
      if (!tester.binding.hasScheduledFrame) break;
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpRouterApp(
    WidgetTester tester,
    String initialLocation, {
    Locale locale = const Locale('en'),
  }) {
    return tester.pumpApp(
      router: createAppRouter(initialLocation: initialLocation),
      cubits: TestAppCubits(
        preferences: getIt<PreferencesCubit>(),
        language: getIt<LanguageCubit>(),
        favorites: getIt<FavoritesCubit>(),
        recentHistory: getIt<RecentHistoryCubit>(),
        comparison: getIt<ComparisonCubit>(),
        teams: getIt<TeamsCubit>(),
      ),
      locale: locale,
    );
  }

  group('AppRouter canonical routes', () {
    testWidgets(
      'replacing detail resets its state and actions to the new Pokemon',
      (tester) async {
        final repository = getIt<IPokemonRepository>();
        await getIt.unregister<IPokemonRepository>();
        getIt.registerSingleton<IPokemonRepository>(
          _RequestedPokemonRepository(),
        );
        addTearDown(() async {
          await getIt.unregister<IPokemonRepository>();
          getIt.registerSingleton<IPokemonRepository>(repository);
        });
        final cubits = TestAppCubits();
        addTearDown(cubits.close);
        final router = createAppRouter(
          initialLocation: AppRoutes.pokemon('bulbasaur'),
        );
        addTearDown(router.dispose);

        await mockNetworkImagesFor(() async {
          await tester.pumpApp(router: router, cubits: cubits);
          await settle(tester);
          final previousBloc = tester
              .element(find.byType(PokemonDetailPage))
              .read<PokemonDetailBloc>();
          expect(
            (previousBloc.state as PokemonDetailSuccess).pokemon.name,
            'bulbasaur',
          );
          await tester.tap(find.byIcon(Icons.star_border_rounded));
          await tester.pump();

          router.go(AppRoutes.pokemon('pikachu'));
          await settle(tester);

          final currentBloc = tester
              .element(find.byType(PokemonDetailPage))
              .read<PokemonDetailBloc>();
          expect(
            (currentBloc.state as PokemonDetailSuccess).pokemon.name,
            'pikachu',
          );
          expect(previousBloc.isClosed, isTrue);
          expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);
          expect(cubits.recentHistory.state.recentPokemon.first.pokemon.id, 25);

          await tester.tap(find.byIcon(Icons.favorite_border_rounded));
          await tester.pump();
          expect(cubits.favorites.isFavorite(25), isTrue);
          expect(cubits.favorites.isFavorite(1), isFalse);
          await tester.tap(find.byIcon(Icons.compare_arrows_rounded));
          await tester.pump();
          expect(cubits.comparison.state.entries.single.id, 25);
        });
      },
    );

    testWidgets('navigating to / loads HomePage', (tester) async {
      await pumpRouterApp(tester, AppRoutes.home);
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets(
      'a ?query= update reuses the mounted HomeBloc and fills the field',
      (tester) async {
        await mockNetworkImagesFor(() async {
          final router = createAppRouter(initialLocation: AppRoutes.home);
          addTearDown(router.dispose);
          final cubits = TestAppCubits();
          addTearDown(cubits.close);

          await tester.pumpApp(router: router, cubits: cubits);
          await tester.pumpAndSettle();

          final blocBefore = tester
              .element(find.byType(HomePage))
              .read<HomeBloc>();

          router.go('/?query=pikachu');
          await tester.pumpAndSettle();

          final blocAfter = tester
              .element(find.byType(HomePage))
              .read<HomeBloc>();
          expect(identical(blocBefore, blocAfter), isTrue);
          expect(blocAfter.state.pokemonIndex, isNotEmpty);
          expect(
            blocAfter.state.pokemonIndex,
            equals(blocBefore.state.pokemonIndex),
          );
          final textField = tester.widget<TextField>(find.byType(TextField));
          expect(textField.controller?.text, 'pikachu');
        });
      },
    );

    for (final link in const [
      'pokefinder://pokemon/pikachu',
      'pokefinder:///pokemon/pikachu',
      '//pokemon/pikachu',
    ]) {
      testWidgets('deep link $link resolves to the detail route', (
        tester,
      ) async {
        await mockNetworkImagesFor(() async {
          await pumpRouterApp(tester, link);
          await settle(tester);

          expect(find.byType(PokemonDetailPage), findsOneWidget);
          final detail = tester.widget<PokemonDetailPage>(
            find.byType(PokemonDetailPage),
          );
          expect(detail.pokemonName, 'pikachu');
        });
      });
    }

    testWidgets('an https URL with a double slash is not rewritten', (
      tester,
    ) async {
      await pumpRouterApp(tester, 'https://example.com//pokemon/pikachu');
      await tester.pumpAndSettle();

      expect(find.byType(PokemonDetailPage), findsNothing);
      expect(find.byType(RouteErrorPage), findsOneWidget);
    });

    testWidgets('navigating to /pokemon/pikachu resolves to Detail with name', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        await pumpRouterApp(tester, AppRoutes.pokemon('pikachu'));
        await settle(tester);

        expect(find.byType(PokemonDetailPage), findsOneWidget);
        final detailWidget = tester.widget<PokemonDetailPage>(
          find.byType(PokemonDetailPage),
        );
        expect(detailWidget.pokemonName, equals('pikachu'));
      });
    });

    testWidgets(
      'navigating to /pokemon/25 resolves to Detail with numeric ID',
      (tester) async {
        await mockNetworkImagesFor(() async {
          await pumpRouterApp(tester, AppRoutes.pokemon('25'));
          await settle(tester);

          expect(find.byType(PokemonDetailPage), findsOneWidget);
          final detailWidget = tester.widget<PokemonDetailPage>(
            find.byType(PokemonDetailPage),
          );
          expect(detailWidget.pokemonName, equals('25'));
        });
      },
    );

    testWidgets(
      'navigating to invalid param /pokemon/invalid!param renders RouteErrorPage',
      (tester) async {
        await pumpRouterApp(tester, '/pokemon/invalid!param');
        await tester.pumpAndSettle();

        expect(find.byType(RouteErrorPage), findsOneWidget);
        expect(find.byType(PokemonDetailPage), findsNothing);
      },
    );

    testWidgets(
      'navigating to negative or zero ID /pokemon/0 renders RouteErrorPage',
      (tester) async {
        await pumpRouterApp(tester, '/pokemon/0');
        await tester.pumpAndSettle();

        expect(find.byType(RouteErrorPage), findsOneWidget);
        expect(find.byType(PokemonDetailPage), findsNothing);
      },
    );

    testWidgets('navigating to unknown route renders RouteErrorPage', (
      tester,
    ) async {
      await pumpRouterApp(tester, '/random_unsupported_path');
      await tester.pumpAndSettle();

      expect(find.byType(RouteErrorPage), findsOneWidget);
    });

    testWidgets(
      'navigating to unknown route under Italian locale displays localized error',
      (tester) async {
        await pumpRouterApp(
          tester,
          '/random_unsupported_path',
          locale: const Locale('it'),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RouteErrorPage), findsOneWidget);
        expect(find.text('Pagina non trovata'), findsNWidgets(2));
        expect(
          find.text('Il Pokémon o la pagina richiesta non è stata trovata.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'tapping Go to Home from RouteErrorPage navigates to HomePage',
      (tester) async {
        await pumpRouterApp(tester, '/random_unsupported_path');
        await tester.pumpAndSettle();

        expect(find.byType(RouteErrorPage), findsOneWidget);

        await tester.tap(find.text('Go to Home'));
        await tester.pumpAndSettle();

        expect(find.byType(HomePage), findsOneWidget);
      },
    );

    testWidgets(
      'returning from detail to home preserves search text and drops focus',
      (tester) async {
        await mockNetworkImagesFor(() async {
          await pumpRouterApp(tester, AppRoutes.home);
          await tester.pumpAndSettle();

          // Type search query and maintain focus
          final textFieldFinder = find.byType(TextField);
          await tester.enterText(textFieldFinder, 'pikachu');
          await tester.pumpAndSettle();

          // Submit search
          await tester.tap(find.text('Search'), warnIfMissed: false);
          await settle(tester);

          expect(find.byType(PokemonDetailPage), findsOneWidget);

          // Pop back to home via AppBar back button
          await tester.tap(find.byType(BackButton), warnIfMissed: false);
          await tester.pumpAndSettle();

          expect(find.byType(HomePage), findsOneWidget);
          final textField = tester.widget<TextField>(find.byType(TextField));
          expect(textField.controller?.text, equals('pikachu'));
          // O8: the home page unfocuses before pushing the detail route, so
          // coming back must not raise the soft keyboard again.
          expect(textField.focusNode?.hasFocus, isFalse);
        });
      },
    );

    testWidgets('navigating to /favorites loads FavoritesPage', (tester) async {
      await mockNetworkImagesFor(() async {
        await pumpRouterApp(tester, AppRoutes.favorites);
        await settle(tester);

        expect(find.byType(FavoritesPage), findsOneWidget);
      });
    });

    testWidgets('navigating to /pokedex loads PokedexBrowsePage', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        await pumpRouterApp(tester, AppRoutes.pokedex);
        await settle(tester);

        expect(find.byType(PokedexBrowsePage), findsOneWidget);
      });
    });

    testWidgets('navigating to /compare loads ComparisonPage', (tester) async {
      await mockNetworkImagesFor(() async {
        getIt<ComparisonCubit>().clear();
        await pumpRouterApp(tester, AppRoutes.compare);
        await settle(tester);

        expect(find.byType(ComparisonPage), findsOneWidget);
      });
    });

    testWidgets('navigating to /settings loads SettingsPage', (tester) async {
      await mockNetworkImagesFor(() async {
        await pumpRouterApp(tester, AppRoutes.settings);
        await settle(tester);

        expect(find.byType(SettingsPage), findsOneWidget);
      });
    });

    testWidgets('navigating to /teams loads TeamsListPage', (tester) async {
      await mockNetworkImagesFor(() async {
        await pumpRouterApp(tester, AppRoutes.teams);
        await settle(tester);

        expect(find.byType(TeamsListPage), findsOneWidget);
      });
    });

    testWidgets('navigating to /teams/:teamId loads TeamDetailPage', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        final teamId = getIt<TeamsCubit>().createTeam('Router Team');
        await pumpRouterApp(tester, AppRoutes.team(teamId));
        await settle(tester);

        expect(find.byType(TeamDetailPage), findsOneWidget);
        expect(find.text('Router Team'), findsOneWidget);
      });
    });
  });
}
