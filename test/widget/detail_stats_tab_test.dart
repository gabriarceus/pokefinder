import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/tabs/detail_stats_tab.dart';

import '../fixtures/pokemon_fixture.dart';
import '../helpers/pump_app.dart';

void main() {
  Future<void> pumpTab(WidgetTester tester, {required int statCount}) {
    final pokemon = buildPokemon(
      stats: [for (var i = 0; i < statCount; i++) 45 + i],
    );
    return tester.pumpApp(
      home: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverOverlapAbsorber(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              sliver: const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ),
          ],
          body: DetailStatsTab(pokemon: pokemon),
        ),
      ),
    );
  }

  testWidgets('keeps the missing-stats fallback inside the scrollable tab', (
    tester,
  ) async {
    await pumpTab(tester, statCount: 2);
    await tester.pumpAndSettle();

    expect(find.text('Stats not available'), findsOneWidget);
    // Inside NestedScrollView the fallback must keep the overlap injector,
    // otherwise it sits under the pinned header.
    expect(
      find.byType(SliverOverlapInjector, skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.text('Stats not available'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('renders the stat table when every stat is present', (
    tester,
  ) async {
    await pumpTab(tester, statCount: 6);
    await tester.pumpAndSettle();

    expect(find.text('Stats not available'), findsNothing);
    expect(find.text('Base Stats'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
  });
}
