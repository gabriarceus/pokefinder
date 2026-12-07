import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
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
        home: Scaffold(body: RecentHistoryShelf(onSelectQuery: _ignoreQuery)),
        cubits: cubits,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(2.0)),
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
    });
  });
}
