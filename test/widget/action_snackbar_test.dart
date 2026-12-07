import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/src/1_presentation/widgets/pokedex/pokemon_card.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '../helpers/pump_app.dart';

const _bulbasaurEntry = PokemonIndexEntry(
  id: 1,
  name: 'bulbasaur',
  detailUrl: 'https://pokeapi.co/api/v2/pokemon/1/',
  types: [PokemonType.grass, PokemonType.poison],
);

/// Hosts one [PokemonCard] with a button that unmounts it, so an action
/// snackbar outlives the widget that showed it.
class _CardHost extends StatefulWidget {
  const _CardHost({required this.entry});

  final PokemonIndexEntry entry;

  @override
  State<_CardHost> createState() => _CardHostState();
}

class _CardHostState extends State<_CardHost> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          if (_visible)
            SizedBox(
              width: 200,
              height: 240,
              child: PokemonCard(entry: widget.entry),
            ),
          TextButton(
            onPressed: () => setState(() => _visible = false),
            child: const Text('unmount card'),
          ),
        ],
      ),
    );
  }
}

/// Lets the mocked image requests complete, then settles the animations.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const _CardHost(entry: _bulbasaurEntry),
      ),
      GoRoute(
        path: '/compare',
        builder: (_, _) => const Scaffold(body: Text('Comparison route')),
      ),
      GoRoute(
        path: '/teams/:teamId',
        builder: (_, _) => const Scaffold(body: Text('Team route')),
      ),
    ],
  );
}

void main() {
  testWidgets(
    'comparison view action still navigates after the source card unmounts',
    (tester) async {
      await mockNetworkImagesFor(() async {
        final router = _buildRouter();
        addTearDown(router.dispose);
        final cubits = TestAppCubits();
        addTearDown(cubits.close);

        await tester.pumpApp(router: router, cubits: cubits);
        await _settle(tester);

        await tester.longPress(find.byType(PokemonCard));
        await _settle(tester);
        await tester.tap(find.text('Add to comparison'));
        await _settle(tester);

        expect(find.text('Added to comparison'), findsOneWidget);
        expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);

        await tester.tap(find.text('unmount card'));
        await _settle(tester);
        expect(find.byType(PokemonCard), findsNothing);

        await tester.tap(find.widgetWithText(SnackBarAction, 'View'));
        await _settle(tester);

        expect(find.text('Comparison route'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'team view action still navigates after the source card unmounts',
    (tester) async {
      await mockNetworkImagesFor(() async {
        final router = _buildRouter();
        addTearDown(router.dispose);
        final cubits = TestAppCubits();
        addTearDown(cubits.close);
        cubits.teams.createTeam('Team');

        await tester.pumpApp(router: router, cubits: cubits);
        await _settle(tester);

        await tester.longPress(find.byType(PokemonCard));
        await _settle(tester);
        await tester.tap(find.text('Add to team'));
        await _settle(tester);
        await tester.tap(find.text('Team'));
        await _settle(tester);

        expect(find.text('Added to Team'), findsOneWidget);
        expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);

        await tester.tap(find.text('unmount card'));
        await _settle(tester);
        expect(find.byType(PokemonCard), findsNothing);

        await tester.tap(find.widgetWithText(SnackBarAction, 'View'));
        await _settle(tester);

        expect(find.text('Team route'), findsOneWidget);
      });
    },
  );
}
