import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/sprite_gallery_widget.dart';
import 'package:pokefinder/src/3_domain/entities/pokemon_sprites.dart';

import '../fixtures/pokemon_fixture.dart';
import '../helpers/pump_app.dart';

Future<void> _pumpHarness(
  WidgetTester tester, {
  required Widget child,
  Locale locale = const Locale('en'),
}) {
  return tester.pumpApp(
    locale: locale,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('SpriteGalleryWidget', () {
    testWidgets('renders the available variants with localized labels', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(
          sprite: 'front.png',
          sprites: const PokemonSprites(
            frontDefault: 'front.png',
            backDefault: 'back.png',
            frontShiny: 'front-shiny.png',
            artworkDefault: 'art.png',
            homeDefault: 'home.png',
          ),
        );

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sprite Gallery'), findsOneWidget);
        expect(find.text('Official artwork'), findsOneWidget);
        expect(find.text('Front (default)'), findsOneWidget);
        expect(find.text('Back (default)'), findsOneWidget);
        expect(find.text('Front (shiny)'), findsOneWidget);
        expect(find.text('Home (default)'), findsOneWidget);
        // Missing optionals are omitted, not blank holes.
        expect(find.text('Front (female)'), findsNothing);
      });
    });

    testWidgets('empty payload renders a placeholder without crashing', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(sprite: '');

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        expect(find.text('Sprite Gallery'), findsOneWidget);
        expect(find.text('No data available'), findsOneWidget);
        expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
      });
    });

    testWidgets('failed images render placeholder icons, never raw text', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(
          sprite: 'https://invalid/front.png',
          sprites: const PokemonSprites(
            artworkDefault: 'https://invalid/art.png',
          ),
        );

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        // Every network image must carry an errorBuilder that resolves to a
        // placeholder icon (no raw emoticons, no blank holes).
        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images, isNotEmpty);
        final context = tester.element(find.byType(SpriteGalleryWidget));
        for (final image in images) {
          expect(image.errorBuilder, isNotNull);
          final errorWidget = image.errorBuilder!(
            context,
            Exception('network failure'),
            null,
          );
          expect(errorWidget, isA<Icon>());
          expect((errorWidget as Icon).icon, Icons.broken_image_outlined);
        }
        expect(find.textContaining(':('), findsNothing);
      });
    });

    testWidgets('semantics announce variant names', (tester) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(
          sprite: 'front.png',
          sprites: const PokemonSprites(
            artworkDefault: 'art.png',
            frontDefault: 'front.png',
          ),
        );

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Official artwork'), findsOneWidget);
        expect(find.bySemanticsLabel('Front (default)'), findsOneWidget);
      });
    });

    testWidgets('tapping a variant opens a preview dialog', (tester) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(
          sprite: 'front.png',
          sprites: const PokemonSprites(artworkDefault: 'art.png'),
        );

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        final handle = tester.ensureSemantics();
        try {
          final node = tester.getSemantics(
            find.bySemanticsLabel('Official artwork'),
          );
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );
        } finally {
          handle.dispose();
        }

        await tester.tap(find.text('Official artwork'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(CloseButton), findsOneWidget);

        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
      });
    });

    testWidgets('preview dialog does not overflow on compact landscape', (
      tester,
    ) async {
      await mockNetworkImagesFor(() async {
        tester.view.physicalSize = const Size(568, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final pokemon = buildPokemon(
          sprite: 'front.png',
          sprites: const PokemonSprites(artworkDefault: 'art.png'),
        );

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Official artwork'));
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('localizes variant labels in Italian', (tester) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(
          sprite: 'front.png',
          sprites: const PokemonSprites(
            artworkDefault: 'art.png',
            frontDefault: 'front.png',
          ),
        );

        await _pumpHarness(
          tester,
          locale: const Locale('it'),
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        expect(find.text('Galleria degli sprite'), findsOneWidget);
        expect(find.text('Artwork ufficiale'), findsOneWidget);
        expect(find.text('Fronte (normale)'), findsOneWidget);
      });
    });

    testWidgets('renders the variants in a horizontal strip', (tester) async {
      await mockNetworkImagesFor(() async {
        final pokemon = buildPokemon(
          sprite: 'front.png',
          sprites: const PokemonSprites(
            frontDefault: 'front.png',
            backDefault: 'back.png',
            artworkDefault: 'art.png',
          ),
        );

        await _pumpHarness(
          tester,
          child: SpriteGalleryWidget(pokemon: pokemon),
        );
        await tester.pumpAndSettle();

        final listView = tester.widget<ListView>(
          find.descendant(
            of: find.byType(SpriteGalleryWidget),
            matching: find.byType(ListView),
          ),
        );
        expect(listView.scrollDirection, Axis.horizontal);
      });
    });
  });
}
