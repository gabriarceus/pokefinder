import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/tabs/detail_items_games_tab.dart';
import 'package:pokefinder/src/2_application/bloc/detail_game_version_cubit/detail_game_version_cubit.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '../fixtures/pokemon_fixture.dart';
import '../helpers/pump_app.dart';

void main() {
  Future<void> pumpTab(
    WidgetTester tester, {
    required Pokemon pokemon,
    required List<PokemonEncounter> encounters,
  }) {
    final versions = DetailGameVersionCubit()
      ..initialize(pokemon, encounters: encounters);
    addTearDown(versions.close);
    return tester.pumpApp(
      home: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverOverlapAbsorber(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              sliver: const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ),
          ],
          body: BlocProvider<DetailGameVersionCubit>.value(
            value: versions,
            child: DetailItemsGamesTab(
              pokemon: pokemon,
              encounters: encounters,
              isLoadingEncounters: false,
              encountersFailure: null,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows noData under the game versions when there are none', (
    tester,
  ) async {
    final pokemon = buildPokemon(
      gameIndices: const [],
      heldItems: const [
        PokemonHeldItem(name: 'light-ball', rarity: 5, version: 'gold'),
      ],
    );

    await pumpTab(tester, pokemon: pokemon, encounters: const []);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Game Versions'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();

    expect(find.text('Game Versions'), findsOneWidget);
    expect(find.text('No data available'), findsOneWidget);
  });

  testWidgets('builds encounter cards lazily', (tester) async {
    final encounters = [
      for (var i = 0; i < 60; i++)
        PokemonEncounter(
          rawLocationAreaName: 'route-$i',
          versions: const ['gold'],
        ),
    ];
    final pokemon = buildPokemon(gameIndices: const ['gold']);

    await pumpTab(tester, pokemon: pokemon, encounters: encounters);
    await tester.pumpAndSettle();

    final builtCards = find.byType(ListTile).evaluate().length;
    expect(builtCards, greaterThan(0));
    expect(builtCards, lessThan(30));
  });
}
