import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pokefinder/l10n/abilities_db.dart';
import 'package:pokefinder/l10n/items_db.dart';
import 'package:pokefinder/l10n/locations_db.dart';
import 'package:pokefinder/l10n/moves_db.dart';
import 'package:pokefinder/l10n/translation_helper.dart';

import '../helpers/pump_app.dart';

/// Coverage contract for bulk slug translations (abilities, moves, items,
/// locations): every rendered key has an EN title-case rendering and either
/// an IT database entry or the explicitly documented title-case fallback.
/// Unknown slugs must never surface as raw hyphenated slugs or ALL-CAPS text.
void main() {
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

  group('translation database integrity', () {
    test('databases are non-empty', () {
      expect(abilitiesDb, isNotEmpty);
      expect(movesDb, isNotEmpty);
      expect(itemsDb, isNotEmpty);
      expect(locationsDb, isNotEmpty);
    });

    test('keys are canonical API slugs', () {
      final slugPattern = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');
      for (final entry in [
        ...abilitiesDb.entries,
        ...movesDb.entries,
        ...itemsDb.entries,
        ...locationsDb.entries,
      ]) {
        expect(
          slugPattern.hasMatch(entry.key),
          isTrue,
          reason: 'key "${entry.key}" is not a canonical slug',
        );
        expect(entry.value.trim(), isNotEmpty);
      }
    });

    test('values are display text, never raw slugs in caps', () {
      for (final value in [
        ...abilitiesDb.values,
        ...movesDb.values,
        ...itemsDb.values,
        ...locationsDb.values,
      ]) {
        expect(value.contains('-'), isFalse, reason: '"$value" looks raw');
        expect(
          value,
          isNot(equals(value.toUpperCase())),
          reason: '"$value" must not be ALL-CAPS',
        );
      }
    });
  });

  group('ARB hygiene', () {
    test('files start without a UTF-8 BOM and parse as JSON', () {
      for (final path in [
        'lib/l10n/app_en.arb',
        'lib/l10n/app_it.arb',
        'lib/l10n/locations_db.dart',
        'lib/l10n/abilities_db.dart',
        'lib/l10n/moves_db.dart',
        'lib/l10n/items_db.dart',
      ]) {
        final bytes = File(path).readAsBytesSync();
        expect(
          bytes.take(3).toList(),
          isNot(equals([0xEF, 0xBB, 0xBF])),
          reason: '$path starts with a UTF-8 BOM',
        );
      }

      for (final path in ['lib/l10n/app_en.arb', 'lib/l10n/app_it.arb']) {
        final content = utf8.decode(File(path).readAsBytesSync());
        expect(() => jsonDecode(content), returnsNormally, reason: path);
      }
    });
  });

  group('translateItem', () {
    testWidgets('resolves known items in Italian', (tester) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('it'),
        builder: (context) => Text(context.translateItem('kings-rock')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Roccia di Re'), findsOneWidget);
    });

    testWidgets('falls back to title case in English', (tester) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('en'),
        builder: (context) => Text(context.translateItem('kings-rock')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kings Rock'), findsOneWidget);
    });

    testWidgets('unknown slugs fall back to title case, never raw', (
      tester,
    ) async {
      for (final locale in [const Locale('en'), const Locale('it')]) {
        await pumpTestWidget(
          tester,
          locale: locale,
          builder: (context) => Text(context.translateItem('mystery-item-xyz')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mystery Item Xyz'), findsOneWidget);
        expect(find.text('mystery-item-xyz'), findsNothing);
        expect(find.text('MYSTERY ITEM XYZ'), findsNothing);
      }
    });
  });

  group('fallback contract for all slug translators', () {
    testWidgets('unknown slugs never render raw or in caps', (tester) async {
      for (final locale in [const Locale('en'), const Locale('it')]) {
        await pumpTestWidget(
          tester,
          locale: locale,
          builder: (context) => Column(
            children: [
              Text(context.translateAbility('mystery-ability-xyz')),
              Text(context.translateMove('mystery-move-xyz')),
              Text(context.translateItem('mystery-item-xyz')),
              Text(context.translateLocation('mystery-location-xyz')),
              Text(context.translateType('mystery-type-xyz')),
              Text(context.translateGameVersion('mystery-game-xyz')),
              Text(context.translateGeneration('mystery-generation-xyz')),
              Text(context.translateHabitat('mystery-habitat-xyz')),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mystery Ability Xyz'), findsOneWidget);
        expect(find.text('Mystery Move Xyz'), findsOneWidget);
        expect(find.text('Mystery Item Xyz'), findsOneWidget);
        expect(find.text('Mystery Location Xyz'), findsOneWidget);
        expect(find.text('Mystery Type Xyz'), findsOneWidget);
        expect(find.text('Mystery Game Xyz'), findsOneWidget);
        expect(find.text('Mystery Generation Xyz'), findsOneWidget);
        expect(find.text('Mystery Habitat Xyz'), findsOneWidget);
        expect(find.textContaining('-xyz'), findsNothing);
        expect(find.textContaining('MYSTERY'), findsNothing);
      }
    });

    testWidgets('uppercase unknown input never renders in caps', (
      tester,
    ) async {
      await pumpTestWidget(
        tester,
        locale: const Locale('en'),
        builder: (context) => Column(
          children: [
            Text(context.translateAbility('MYSTERY-ABILITY')),
            Text(context.translateMove('MYSTERY-MOVE')),
            Text(context.translateItem('MYSTERY-ITEM')),
            Text(context.translateLocation('MYSTERY-LOCATION')),
            Text(context.translateType('MYSTERY-TYPE')),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mystery Ability'), findsOneWidget);
      expect(find.text('Mystery Move'), findsOneWidget);
      expect(find.text('Mystery Item'), findsOneWidget);
      expect(find.text('Mystery Location'), findsOneWidget);
      expect(find.text('Mystery Type'), findsOneWidget);
      expect(find.textContaining('MYSTERY'), findsNothing);
    });
  });
}
