import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/sprite_box_image.dart';

import '../helpers/pump_app.dart';

void main() {
  group('SpriteBoxImage', () {
    testWidgets('never loads an empty URL and scales its fallback icon', (
      tester,
    ) async {
      Future<double> iconSizeFor(double boxSize) async {
        await tester.pumpApp(
          home: Scaffold(
            body: Center(
              child: SpriteBoxImage(sprite: '', size: boxSize),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsNothing);
        expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
        return tester
            .widget<Icon>(find.byIcon(Icons.broken_image_outlined))
            .size!;
      }

      final small = await iconSizeFor(60);
      final large = await iconSizeFor(120);

      expect(small, closeTo(60 * 0.34, 0.01));
      expect(large, closeTo(120 * 0.34, 0.01));
      expect(large, greaterThan(small));
    });
  });
}
