import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/src/1_presentation/widgets/home/recent_history_shelf.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '../helpers/pump_app.dart';

void _ignoreQuery(String _) {}

void main() {
  testWidgets('recent cards keep usable image space at 2.0x text scale', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cubits = TestAppCubits();
      addTearDown(cubits.close);
      cubits.recentHistory.addRecentPokemon(
        const PokemonSummary(
          id: 3,
          name: 'venusaur',
          spriteUrl: 'https://example.com/venusaur.png',
        ),
      );

      await tester.pumpApp(
        home: const Scaffold(
          body: RecentHistoryShelf(onSelectQuery: _ignoreQuery),
        ),
        cubits: cubits,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final image = find.descendant(
        of: find.byType(RecentHistoryShelf),
        matching: find.byType(Image),
      );
      expect(image, findsOneWidget);
      expect(tester.getSize(image).height, greaterThan(40));
      expect(tester.getSize(find.text('#0003')).height, lessThan(60));

      final handle = tester.ensureSemantics();
      try {
        final node = tester.getSemantics(
          find.bySemanticsLabel('#0003, Venusaur'),
        );
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        // Name must not be announced a second time as a separate semantics node.
        expect(find.bySemanticsLabel('Venusaur'), findsNothing);
      } finally {
        handle.dispose();
      }
    });
  });

  testWidgets('tapping the sprite opens detail while remove clears history', (
    tester,
  ) async {
    await mockNetworkImagesFor(() async {
      final cubits = TestAppCubits();
      addTearDown(cubits.close);
      cubits.recentHistory.addRecentPokemon(
        const PokemonSummary(
          id: 3,
          name: 'venusaur',
          spriteUrl: 'https://example.com/venusaur.png',
        ),
      );

      String? openedName;
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(
              body: RecentHistoryShelf(onSelectQuery: _ignoreQuery),
            ),
          ),
          GoRoute(
            path: '/pokemon/:name',
            builder: (_, state) {
              openedName = state.pathParameters['name'];
              return const Scaffold(body: Text('Detail'));
            },
          ),
        ],
      );

      await tester.pumpApp(router: router, cubits: cubits);
      await tester.pumpAndSettle();

      final imageFinder = find.descendant(
        of: find.byType(RecentHistoryShelf),
        matching: find.byType(Image),
      );
      final closeFinder = find.byIcon(Icons.close);
      // The close button touch target must stay above the sprite.
      expect(
        tester.getTopLeft(imageFinder).dy,
        greaterThanOrEqualTo(tester.getBottomRight(closeFinder).dy),
      );

      await tester.tap(imageFinder);
      await tester.pumpAndSettle();
      expect(openedName, 'venusaur');

      router.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Remove from history: Venusaur'));
      await tester.pumpAndSettle();
      expect(cubits.recentHistory.state.recentPokemon, isEmpty);
    });
  });
}
