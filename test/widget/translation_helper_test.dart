import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/l10n/translation_helper.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '../helpers/pump_app.dart';

void main() {
  group('TranslationExtension Tests', () {
    Future<void> pumpTestWidget(
      WidgetTester tester, {
      required Locale locale,
      required Widget Function(BuildContext context) builder,
    }) {
      return tester.pumpApp(
        locale: locale,
        home: Scaffold(body: Builder(builder: builder)),
      );
    }

    testWidgets(
      'Translates abilities to Italian and falls back to default formatting in English',
      (tester) async {
        // Italian Locale
        await pumpTestWidget(
          tester,
          locale: const Locale('it'),
          builder: (context) {
            return Text(context.translateAbility('skill-link'));
          },
        );
        await tester.pumpAndSettle();
        expect(find.text('Abillegame'), findsOneWidget);

        // English Locale (should format default)
        await pumpTestWidget(
          tester,
          locale: const Locale('en'),
          builder: (context) {
            return Text(context.translateAbility('skill-link'));
          },
        );
        await tester.pumpAndSettle();
        expect(find.text('Skill Link'), findsOneWidget);
      },
    );

    testWidgets(
      'Translates moves to Italian and falls back to default formatting in English',
      (tester) async {
        // Italian Locale
        await pumpTestWidget(
          tester,
          locale: const Locale('it'),
          builder: (context) {
            return Text(context.translateMove('skill-swap'));
          },
        );
        await tester.pumpAndSettle();
        expect(find.text('Baratto'), findsOneWidget);

        // English Locale
        await pumpTestWidget(
          tester,
          locale: const Locale('en'),
          builder: (context) {
            return Text(context.translateMove('skill-swap'));
          },
        );
        await tester.pumpAndSettle();
        expect(find.text('Skill Swap'), findsOneWidget);
      },
    );

    testWidgets('Translates location routes to Italian', (tester) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) {
          return Text(context.translateLocation('kanto-route-1-area'));
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Percorso 1 (Kanto)'), findsOneWidget);
    });

    testWidgets('Translates Legends Arceus routes to Italian', (tester) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) => Column(
          children: [
            Text(context.translateLocation('hisui-route-1')),
            Text(context.translateLocation('hisui-route-1-area')),
            Text(context.translateLocation('mt-coronet-1f')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Percorso 1 (Hisui)'), findsNWidgets(2));
      expect(find.text('Monte Corona 1F'), findsOneWidget);
    });

    testWidgets(
      'Falls back to the whole English name when part of a location has no translation',
      (tester) async {
        await pumpTestWidget(
          tester,
          locale: const Locale('it'),
          builder: (context) => Text(
            context.translateLocation(
              'kanto-route-2-south-towards-viridian-city',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Kanto Route 2 South Towards Viridian City'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Drops the area suffix from a translated location', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) =>
            Text(context.translateLocation('trophy-garden-area')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Giardino Trofeo'), findsOneWidget);
    });

    testWidgets('Translates locations whose slug ends in an area word', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) => Column(
          children: [
            Text(context.translateLocation('fight-area')),
            Text(context.translateLocation('resort-area')),
            Text(context.translateLocation('survival-area')),
            Text(context.translateLocation('mt-coronet')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Area Sfida'), findsOneWidget);
      expect(find.text('Area Svago'), findsOneWidget);
      expect(find.text('Area Provviste'), findsOneWidget);
      expect(find.text('Monte Corona'), findsOneWidget);
    });

    testWidgets(
      'Translates non-route locations using database lookup in Italian',
      (tester) async {
        await pumpTestWidget(
          tester,
          locale: const Locale('it'),
          builder: (context) {
            return Text(context.translateLocation('abandoned-ship'));
          },
        );
        await tester.pumpAndSettle();
        expect(find.text('Vecchia Nave'), findsOneWidget);
      },
    );

    testWidgets('Translates game versions using AppLocalizations', (
      tester,
    ) async {
      // Italian Locale
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) {
          return Text(
            context.translateGameVersion('omega-ruby-alpha-sapphire'),
          );
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Rubino Omega/Zaffiro Alpha'), findsOneWidget);

      // English Locale
      await pumpTestWidget(
        tester,
        locale: const Locale('en'),
        builder: (context) {
          return Text(
            context.translateGameVersion('omega-ruby-alpha-sapphire'),
          );
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Omega Ruby/Alpha Sapphire'), findsOneWidget);
    });

    testWidgets('every known game version and group has a name', (
      tester,
    ) async {
      // Slugs whose Italian name is the title-cased slug itself.
      const sameAsSlug = {'x', 'y', 'colosseum', 'champions'};
      final slugs = {
        for (final version in GameVersionMappings.canonicalVersions) ...[
          version,
          GameVersionMappings.versionGroupFor(version),
        ],
      }.difference(sameAsSlug);
      late BuildContext context;
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      );

      for (final slug in slugs) {
        expect(
          context.translateGameVersion(slug),
          isNot(slug.toDisplayCase()),
          reason: '"$slug" has no name',
        );
      }
    });

    testWidgets('Translates species generation and habitat slugs', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) => Column(
          children: [
            Text(context.translateGeneration('generation-iv')),
            Text(context.translateHabitat('waters-edge')),
            Text(context.translateHabitat('outer-space')),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gen 4'), findsOneWidget);
      expect(find.text("Riva dell'acqua"), findsOneWidget);
      expect(find.text('Outer Space'), findsOneWidget);
    });

    testWidgets('Translates types using AppLocalizations', (tester) async {
      // Italian Locale
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) {
          return Text(context.translateType('fire'));
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Fuoco'), findsOneWidget);

      // English Locale
      await pumpTestWidget(
        tester,
        locale: const Locale('en'),
        builder: (context) {
          return Text(context.translateType('fire'));
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Fire'), findsOneWidget);
    });

    testWidgets('Normalizes casing and whitespace before lookup and fallback', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) => Column(
          children: [
            Text(context.translateGeneration(' GENERATION-IV ')),
            Text(context.translateHabitat(' WATERS-EDGE ')),
            Text(context.translateType('MYSTERY-TYPE')),
            Text(context.translateGameVersion('MYSTERY-GAME')),
            Text(context.translateLocation('FIGHT-AREA')),
            Text(context.translateAbility('OVERGROW')),
            Text(context.translateGameVersion('OMEGA-RUBY-ALPHA-SAPPHIRE')),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gen 4'), findsOneWidget);
      expect(find.text("Riva dell'acqua"), findsOneWidget);
      expect(find.text('Mystery Type'), findsOneWidget);
      expect(find.text('Mystery Game'), findsOneWidget);
      expect(find.text('Area Sfida'), findsOneWidget);
      expect(find.text('Erbaiuto'), findsOneWidget);
      expect(find.text('Rubino Omega/Zaffiro Alpha'), findsOneWidget);
    });
  });
}
