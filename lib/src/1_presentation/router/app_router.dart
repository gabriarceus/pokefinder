import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/src/1_presentation/di/presentation_bloc_factory.dart';
import 'package:pokefinder/src/1_presentation/pages/about/about_page.dart';
import 'package:pokefinder/src/1_presentation/pages/comparison/comparison_page.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/detail_page.dart';
import 'package:pokefinder/src/1_presentation/pages/favorites/favorites_page.dart';
import 'package:pokefinder/src/1_presentation/pages/home/home_page.dart';
import 'package:pokefinder/src/1_presentation/pages/matchups/matchup_page.dart';
import 'package:pokefinder/src/1_presentation/pages/pokedex_browse/pokedex_browse_page.dart';
import 'package:pokefinder/src/1_presentation/pages/route_error/route_error_page.dart';
import 'package:pokefinder/src/1_presentation/pages/teams/team_detail_page.dart';
import 'package:pokefinder/src/1_presentation/pages/teams/teams_list_page.dart';
import 'package:pokefinder/src/1_presentation/pages/settings/settings_page.dart';
import 'package:pokefinder/src/3_domain/helpers/pokemon_route_param_parser.dart';

/// Global application router instance.
final GoRouter appRouter = createAppRouter();

/// Turns a `pokefinder://` deep link into its in-app path.
///
/// Deep links such as `pokefinder://pokemon/pikachu` parse the first segment as
/// the URI host, so they would otherwise miss `/pokemon/:nameOrId`. The same
/// normalization covers the scheme-relative `//pokemon/pikachu` form.
String? _normalizeDeepLink(Uri uri) {
  final isAppLink = uri.scheme == 'pokefinder';
  final isSchemeRelative = !uri.hasScheme && uri.hasAuthority;
  if (!isAppLink && !isSchemeRelative) return null;
  final segments = [
    if (uri.host.isNotEmpty) uri.host,
    ...uri.pathSegments.where((segment) => segment.isNotEmpty),
  ];
  if (segments.isEmpty) return null;
  final path = '/${segments.join('/')}';
  return uri.hasQuery ? '$path?${uri.query}' : path;
}

/// Builds the canonical mobile [GoRouter] configuration for PokéFinder.
GoRouter createAppRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
    redirect: (context, state) => _normalizeDeepLink(state.uri),
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) {
          final query = state.uri.queryParameters['query'] ?? '';
          return BlocProvider(
            create: (_) => createHomeBloc(query),
            child: HomePage(initialQuery: query),
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'pokemon/:nameOrId',
            builder: (BuildContext context, GoRouterState state) {
              final rawParam = state.pathParameters['nameOrId'];
              final validated = parsePokemonRouteParam(rawParam);
              if (validated == null) {
                return const RouteErrorPage();
              }
              final searchQuery = state.uri.queryParameters['search'];
              return BlocProvider(
                key: ValueKey(validated),
                create: (_) => createPokemonDetailBloc(validated),
                child: PokemonDetailPage(
                  pokemonName: validated,
                  searchQuery: searchQuery,
                ),
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: '/pokedex',
        builder: (BuildContext context, GoRouterState state) {
          return const PokedexBrowsePageProvider(child: PokedexBrowsePage());
        },
      ),
      GoRoute(
        path: '/compare',
        builder: (BuildContext context, GoRouterState state) {
          return const ComparisonPage();
        },
      ),
      GoRoute(
        path: '/matchups',
        builder: (BuildContext context, GoRouterState state) {
          final initial = parseMatchupTypesParam(
            state.uri.queryParameters['types'],
          );
          return MatchupPage(initialDefending: initial);
        },
      ),
      GoRoute(
        path: '/favorites',
        builder: (BuildContext context, GoRouterState state) {
          return const FavoritesPage();
        },
      ),
      GoRoute(
        path: '/teams',
        builder: (BuildContext context, GoRouterState state) {
          return const TeamsListPage();
        },
        routes: <RouteBase>[
          GoRoute(
            path: ':teamId',
            builder: (BuildContext context, GoRouterState state) {
              final teamId = state.pathParameters['teamId'] ?? '';
              if (teamId.isEmpty) {
                return const RouteErrorPage();
              }
              return TeamDetailPage(teamId: teamId);
            },
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        builder: (BuildContext context, GoRouterState state) {
          return const SettingsPage();
        },
        routes: <RouteBase>[
          GoRoute(
            path: 'about',
            builder: (BuildContext context, GoRouterState state) {
              return const AboutPage();
            },
          ),
        ],
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) {
      return const RouteErrorPage();
    },
  );
}
