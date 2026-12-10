import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/detail_header.dart';
import 'package:pokefinder/src/1_presentation/pages/matchups/matchup_page.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import '../helpers/pump_app.dart';

Widget _header({
  PokemonType? type1,
  PokemonType? type2,
  String spriteDefault = 'front.png',
  String spriteShiny = 'front-shiny.png',
}) {
  return DetailHeader(
    selectedFormName: 'bulbasaur',
    pokemonId: 1,
    speciesName: 'bulbasaur',
    textColor: Colors.black,
    spriteDefault: spriteDefault,
    spriteShiny: spriteShiny,
    type1: type1,
    type2: type2,
  );
}

GoRouter _routerWithHeader(Widget header, {double? textScale}) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) {
          final body = Scaffold(body: header);
          if (textScale == null) return body;
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: body,
          );
        },
      ),
      GoRoute(
        path: '/matchups',
        builder: (context, state) {
          final initial = parseMatchupTypesParam(
            state.uri.queryParameters['types'],
          );
          return MatchupPage(initialDefending: initial);
        },
      ),
    ],
  );
}

Future<void> _pumpRouter(WidgetTester tester, GoRouter router) {
  return mockNetworkImagesFor(() async {
    await tester.pumpApp(router: router);
    // The sprite images never finish loading under `mockNetworkImagesFor`, so
    // their loading spinner animates forever: pump a bounded number of frames
    // instead of settling.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  });
}

void main() {
  group('DetailHeader matchup entry', () {
    testWidgets('single type chip exposes tooltip and semantics', (
      tester,
    ) async {
      await _pumpRouter(
        tester,
        _routerWithHeader(_header(type1: PokemonType.fire)),
      );

      expect(find.byTooltip('View matchups'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '') == 'Fire, View matchups',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping single chip navigates to preset matchups', (
      tester,
    ) async {
      await _pumpRouter(
        tester,
        _routerWithHeader(_header(type1: PokemonType.fire)),
      );

      await tester.tap(find.byTooltip('View matchups'));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(find.byType(MatchupPage), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '') == 'Defending types: Fire',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping dual-type chip preserves both defending types', (
      tester,
    ) async {
      await _pumpRouter(
        tester,
        _routerWithHeader(
          _header(type1: PokemonType.grass, type2: PokemonType.poison),
        ),
      );

      expect(find.byTooltip('View matchups'), findsNWidgets(2));

      await tester.tap(find.byTooltip('View matchups').first);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(find.byType(MatchupPage), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '') == 'Defending types: Grass, Poison',
        ),
        findsOneWidget,
      );
    });
  });

  group('DetailHeader responsive name row', () {
    testWidgets(
      'keeps both name and dex number readable without overflow on compact screens at 2.0x and 3.0x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final scale in [2.0, 3.0]) {
          await _pumpRouter(
            tester,
            _routerWithHeader(
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _header(type1: PokemonType.fire),
              ),
              textScale: scale,
            ),
          );

          expect(tester.takeException(), isNull, reason: 'scale $scale');
          expect(find.text('#0001'), findsOneWidget);
          final nameWidth = tester.getSize(find.text('Bulbasaur')).width;
          expect(nameWidth, greaterThan(80.0), reason: 'scale $scale');
        }
      },
    );

    testWidgets(
      'grows the number row instead of clipping on wide screens at 2.0 text scale',
      (tester) async {
        tester.view.physicalSize = const Size(800, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await _pumpRouter(
          tester,
          _routerWithHeader(_header(type1: PokemonType.fire), textScale: 2.0),
        );

        expect(tester.takeException(), isNull);

        final numberRow = find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.label ?? '') == 'Bulbasaur, #0001',
        );
        expect(numberRow, findsOneWidget);
        expect(tester.getSize(numberRow).height, greaterThan(44.0));
        expect(find.text('#0001'), findsOneWidget);
      },
    );

    testWidgets(
      'displays canonical parent dex number for alternate forms and fits compact landscape at 2.0x and 3.0x',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final scale in [2.0, 3.0]) {
          await _pumpRouter(
            tester,
            _routerWithHeader(
              const SizedBox(
                height: 112,
                child: DetailHeader(
                  selectedFormName: 'charizard-mega-x',
                  pokemonId: 10034,
                  speciesName: 'charizard',
                  textColor: Colors.white,
                  spriteDefault: 'mega.png',
                  spriteShiny: 'mega-shiny.png',
                  type1: PokemonType.fire,
                  type2: PokemonType.dragon,
                ),
              ),
              textScale: scale,
            ),
          );

          expect(tester.takeException(), isNull, reason: 'scale $scale');
          expect(find.text('#0006'), findsOneWidget);
          expect(find.text('#10034'), findsNothing);
        }
      },
    );

    testWidgets('type chips expose SemanticsAction.tap for screen readers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await _pumpRouter(
          tester,
          _routerWithHeader(_header(type1: PokemonType.fire)),
        );

        final node = tester.getSemantics(
          find.bySemanticsLabel('Fire, View matchups'),
        );
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      } finally {
        semantics.dispose();
      }
    });
  });
}
