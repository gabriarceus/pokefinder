import 'package:flutter_test/flutter_test.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

void main() {
  group('PokemonFormClassifier', () {
    group('Gen 6 Mega Evolution species set', () {
      test('contains the 46 Generation 6 Mega species only', () {
        expect(kGen6MegaSpecies.length, 46);
        expect(
          kGen6MegaSpecies,
          containsAll(['charizard', 'absol', 'venusaur', 'diancie', 'audino']),
        );
        expect(
          kGen6MegaSpecies,
          isNot(
            anyElement(
              isIn(['golurk', 'raichu', 'dragonite', 'groudon', 'kyogre']),
            ),
          ),
        );
      });
    });

    test('classifies all major form categories correctly', () {
      expect(
        PokemonFormClassifier.classifyCategory('absol-mega-z', id: 10066),
        PokemonFormCategory.mega,
      );
      expect(
        PokemonFormClassifier.classifyCategory('charizard-mega-x', id: 10034),
        PokemonFormCategory.mega,
      );
      expect(
        PokemonFormClassifier.classifyCategory('venusaur-mega', id: 10033),
        PokemonFormCategory.mega,
      );
      expect(
        PokemonFormClassifier.classifyCategory('kyogre-primal', id: 10077),
        PokemonFormCategory.primal,
      );
      expect(
        PokemonFormClassifier.classifyCategory('vulpix-alola', id: 10103),
        PokemonFormCategory.regional,
      );
      expect(
        PokemonFormClassifier.classifyCategory('meowth-galar', id: 10161),
        PokemonFormCategory.regional,
      );
      expect(
        PokemonFormClassifier.classifyCategory('zorua-hisui', id: 10238),
        PokemonFormCategory.regional,
      );
      expect(
        PokemonFormClassifier.classifyCategory('wooper-paldea', id: 10253),
        PokemonFormCategory.regional,
      );
      expect(
        PokemonFormClassifier.classifyCategory('gengar-gmax', id: 10198),
        PokemonFormCategory.gmax,
      );
      expect(
        PokemonFormClassifier.classifyCategory('deoxys-attack', id: 10001),
        PokemonFormCategory.battleMode,
      );
      expect(
        PokemonFormClassifier.classifyCategory('rotom-wash', id: 10008),
        PokemonFormCategory.battleMode,
      );
      expect(
        PokemonFormClassifier.classifyCategory(
          'pikachu-original-cap',
          id: 10094,
        ),
        PokemonFormCategory.cosmetic,
      );
      expect(
        PokemonFormClassifier.classifyCategory(
          'mimikyu-totem-disguised',
          id: 10144,
        ),
        PokemonFormCategory.cosmetic,
      );
      expect(
        PokemonFormClassifier.classifyCategory('pikachu-alola-cap', id: 10099),
        PokemonFormCategory.cosmetic,
      );
      expect(
        PokemonFormClassifier.resolveRegionalGroup('pikachu-alola-cap'),
        isNull,
      );
      expect(
        PokemonFormClassifier.classifyCategory('bulbasaur', id: 1),
        PokemonFormCategory.canonical,
      );
      expect(
        PokemonFormClassifier.classifyCategory('pecharunt', id: 1025),
        PokemonFormCategory.canonical,
      );
      expect(
        PokemonFormClassifier.classifyCategory('bulbasaur'),
        PokemonFormCategory.canonical,
      );
      expect(
        PokemonFormClassifier.classifyCategory('pecharunt'),
        PokemonFormCategory.canonical,
      );
    });

    test('resolves regional groups correctly', () {
      expect(
        PokemonFormClassifier.resolveRegionalGroup('vulpix-alola'),
        PokemonRegionalGroup.alola,
      );
      expect(
        PokemonFormClassifier.resolveRegionalGroup('meowth-galar'),
        PokemonRegionalGroup.galar,
      );
      expect(
        PokemonFormClassifier.resolveRegionalGroup('zorua-hisui'),
        PokemonRegionalGroup.hisui,
      );
      expect(
        PokemonFormClassifier.resolveRegionalGroup('wooper-paldea'),
        PokemonRegionalGroup.paldea,
      );
      expect(
        PokemonFormClassifier.resolveRegionalGroup('venusaur-mega'),
        isNull,
      );
    });

    test('resolves parent species ID in O(1) against canonical table', () {
      expect(
        PokemonFormClassifier.resolveParentSpeciesId('charizard-mega-x'),
        6,
      );
      expect(PokemonFormClassifier.resolveParentSpeciesId('venusaur-mega'), 3);
      expect(
        PokemonFormClassifier.resolveParentSpeciesId('kyogre-primal'),
        382,
      );
      expect(PokemonFormClassifier.resolveParentSpeciesId('vulpix-alola'), 37);
      expect(PokemonFormClassifier.resolveParentSpeciesId('meowth-galar'), 52);
      expect(
        PokemonFormClassifier.resolveParentSpeciesId('mr-mime-galar'),
        122,
      );
      expect(PokemonFormClassifier.resolveParentSpeciesId('zorua-hisui'), 570);
      expect(
        PokemonFormClassifier.resolveParentSpeciesId('wooper-paldea'),
        194,
      );
      expect(PokemonFormClassifier.resolveParentSpeciesId('gengar-gmax'), 94);
      expect(PokemonFormClassifier.resolveParentSpeciesId('rotom-wash'), 479);
      expect(
        PokemonFormClassifier.resolveParentSpeciesId('deoxys-attack'),
        386,
      );
      expect(
        PokemonFormClassifier.resolveParentSpeciesId('darmanitan-galar-zen'),
        555,
      );
    });

    test('formats localized display titles in English and Italian', () {
      // Megas
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'charizard-mega-x',
          parentSpeciesName: 'charizard',
          category: PokemonFormCategory.mega,
          languageCode: 'en',
        ),
        'Mega Charizard X',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'charizard-mega-x',
          parentSpeciesName: 'charizard',
          category: PokemonFormCategory.mega,
          languageCode: 'it',
        ),
        'Mega Charizard X',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'magearna-original-mega',
          parentSpeciesName: 'magearna',
          category: PokemonFormCategory.mega,
          languageCode: 'en',
        ),
        'Mega Magearna (Original)',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'meowstic-male-mega',
          parentSpeciesName: 'meowstic-male',
          category: PokemonFormCategory.mega,
          languageCode: 'en',
        ),
        'Mega Meowstic (Male)',
      );

      // Primals
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'kyogre-primal',
          parentSpeciesName: 'kyogre',
          category: PokemonFormCategory.primal,
          languageCode: 'en',
        ),
        'Primal Kyogre',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'kyogre-primal',
          parentSpeciesName: 'kyogre',
          category: PokemonFormCategory.primal,
          languageCode: 'it',
        ),
        'Archeo Kyogre',
      );

      // Regionals
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'vulpix-alola',
          parentSpeciesName: 'vulpix',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.alola,
          languageCode: 'en',
        ),
        'Alolan Vulpix',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'vulpix-alola',
          parentSpeciesName: 'vulpix',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.alola,
          languageCode: 'it',
        ),
        'Vulpix di Alola',
      );

      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'meowth-galar',
          parentSpeciesName: 'meowth',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.galar,
          languageCode: 'en',
        ),
        'Galarian Meowth',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'meowth-galar',
          parentSpeciesName: 'meowth',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.galar,
          languageCode: 'it',
        ),
        'Meowth di Galar',
      );

      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'zorua-hisui',
          parentSpeciesName: 'zorua',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.hisui,
          languageCode: 'en',
        ),
        'Hisuian Zorua',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'zorua-hisui',
          parentSpeciesName: 'zorua',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.hisui,
          languageCode: 'it',
        ),
        'Zorua di Hisui',
      );

      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'wooper-paldea',
          parentSpeciesName: 'wooper',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.paldea,
          languageCode: 'en',
        ),
        'Paldean Wooper',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'wooper-paldea',
          parentSpeciesName: 'wooper',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.paldea,
          languageCode: 'it',
        ),
        'Wooper di Paldea',
      );

      // Gigantamax
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'gengar-gmax',
          parentSpeciesName: 'gengar',
          category: PokemonFormCategory.gmax,
          languageCode: 'en',
        ),
        'Gigantamax Gengar',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'gengar-gmax',
          parentSpeciesName: 'gengar',
          category: PokemonFormCategory.gmax,
          languageCode: 'it',
        ),
        'Gengar Gigamax',
      );

      // Rotom battle modes
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'rotom-wash',
          parentSpeciesName: 'rotom',
          category: PokemonFormCategory.battleMode,
          languageCode: 'en',
        ),
        'Rotom (Wash)',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'rotom-wash',
          parentSpeciesName: 'rotom',
          category: PokemonFormCategory.battleMode,
          languageCode: 'it',
        ),
        'Rotom (Lavaggio)',
      );
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'giratina-origin',
          parentSpeciesName: 'giratina',
          category: PokemonFormCategory.battleMode,
          languageCode: 'it',
        ),
        'Giratina (Originale)',
      );

      // Special species display name formatting
      expect(
        PokemonDisplayNameFormatter.formatDisplayName(
          name: 'mr-mime',
          parentSpeciesName: 'mr-mime',
          category: PokemonFormCategory.canonical,
          languageCode: 'en',
        ),
        'Mr. Mime',
      );
    });

    test('a species id above 1025 is canonical, not an alternate form', () {
      final entry = PokemonFormClassifier.enrichEntries(const [
        PokemonIndexEntry(id: 1026, name: 'newmon', detailUrl: ''),
      ]).single;

      expect(entry.formCategory, PokemonFormCategory.canonical);
      expect(entry.isAlternateForm, isFalse);
      expect(entry.effectiveParentSpeciesId, 1026);
    });

    test('verifies dual generation bounds mapping', () {
      // Mega Evolution: Gen 1 parent, debuted in Gen 6
      expect(
        PokemonFormClassifier.resolveIntroductionGeneration(
          name: 'venusaur-mega',
          category: PokemonFormCategory.mega,
          parentSpeciesId: 3,
        ),
        6,
      );

      // Alolan: Gen 1 parent, debuted in Gen 7
      expect(
        PokemonFormClassifier.resolveIntroductionGeneration(
          name: 'vulpix-alola',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.alola,
          parentSpeciesId: 37,
        ),
        7,
      );

      // Galarian: Gen 1 parent, debuted in Gen 8
      expect(
        PokemonFormClassifier.resolveIntroductionGeneration(
          name: 'meowth-galar',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.galar,
          parentSpeciesId: 52,
        ),
        8,
      );

      // Hisuian: Gen 5 parent, debuted in Gen 8
      expect(
        PokemonFormClassifier.resolveIntroductionGeneration(
          name: 'zorua-hisui',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.hisui,
          parentSpeciesId: 570,
        ),
        8,
      );

      // Paldean: Gen 2 parent, debuted in Gen 9
      expect(
        PokemonFormClassifier.resolveIntroductionGeneration(
          name: 'wooper-paldea',
          category: PokemonFormCategory.regional,
          regionalGroup: PokemonRegionalGroup.paldea,
          parentSpeciesId: 194,
        ),
        9,
      );

      // G-Max: Gen 1 parent, debuted in Gen 8
      expect(
        PokemonFormClassifier.resolveIntroductionGeneration(
          name: 'gengar-gmax',
          category: PokemonFormCategory.gmax,
          parentSpeciesId: 94,
        ),
        8,
      );
    });

    test(
      'enrichEntries sets parent references and hasAlternateForms correctly',
      () {
        final rawEntries = [
          const PokemonIndexEntry(id: 1, name: 'bulbasaur', detailUrl: ''),
          const PokemonIndexEntry(id: 3, name: 'venusaur', detailUrl: ''),
          const PokemonIndexEntry(
            id: 10033,
            name: 'venusaur-mega',
            detailUrl: '',
          ),
          const PokemonIndexEntry(
            id: 10195,
            name: 'venusaur-gmax',
            detailUrl: '',
          ),
          const PokemonIndexEntry(id: 37, name: 'vulpix', detailUrl: ''),
          const PokemonIndexEntry(
            id: 10103,
            name: 'vulpix-alola',
            detailUrl: '',
          ),
        ];

        final enriched = PokemonFormClassifier.enrichEntries(rawEntries);

        final bulbasaur = enriched.firstWhere((e) => e.id == 1);
        expect(bulbasaur.hasAlternateForms, isFalse);
        expect(bulbasaur.availableFormCategories, isEmpty);

        final venusaur = enriched.firstWhere((e) => e.id == 3);
        expect(venusaur.hasAlternateForms, isTrue);
        expect(
          venusaur.availableFormCategories,
          containsAll([PokemonFormCategory.mega, PokemonFormCategory.gmax]),
        );

        final megaVenusaur = enriched.firstWhere((e) => e.id == 10033);
        expect(megaVenusaur.parentSpeciesId, 3);
        expect(megaVenusaur.parentSpeciesName, 'venusaur');
        expect(megaVenusaur.formCategory, PokemonFormCategory.mega);
        expect(megaVenusaur.isAlternateForm, isTrue);
        expect(megaVenusaur.dexNumberDisplay, '#0003');
        expect(megaVenusaur.displayName, 'Mega Venusaur');
        expect(megaVenusaur.formBadgeText, 'MEGA');
        expect(megaVenusaur.effectiveSpeciesGeneration, 1);
        expect(megaVenusaur.effectiveIntroductionGeneration, 6);

        final vulpixAlola = enriched.firstWhere((e) => e.id == 10103);
        expect(vulpixAlola.parentSpeciesId, 37);
        expect(vulpixAlola.parentSpeciesName, 'vulpix');
        expect(vulpixAlola.regionalGroup, PokemonRegionalGroup.alola);
        expect(vulpixAlola.dexNumberDisplay, '#0037');
        expect(vulpixAlola.displayName, 'Alolan Vulpix');
        expect(vulpixAlola.formBadgeText, 'ALOLA');
        expect(
          vulpixAlola.getDisplayName(languageCode: 'it'),
          'Vulpix di Alola',
        );
      },
    );

    test('formats and badges a Mega Z form as Mega', () {
      final entry = PokemonFormClassifier.enrichEntries(const [
        PokemonIndexEntry(id: 359, name: 'absol', detailUrl: ''),
        PokemonIndexEntry(id: 10066, name: 'absol-mega-z', detailUrl: ''),
      ]).firstWhere((e) => e.name == 'absol-mega-z');

      expect(entry.formCategory, PokemonFormCategory.mega);
      expect(entry.displayName, 'Mega Absol Z');
      expect(entry.formBadgeText, 'MEGA Z');
      expect(entry.effectiveIntroductionGeneration, 9);
    });

    test('keeps sub-form qualifiers in regional and G-Max names', () {
      const tauros = PokemonIndexEntry(id: 128, name: 'tauros', detailUrl: '');
      final entries = PokemonFormClassifier.enrichEntries(const [
        tauros,
        PokemonIndexEntry(
          id: 10251,
          name: 'tauros-paldea-combat-breed',
          detailUrl: '',
        ),
        PokemonIndexEntry(
          id: 10178,
          name: 'darmanitan-galar-zen',
          detailUrl: '',
        ),
        PokemonIndexEntry(
          id: 10227,
          name: 'urshifu-rapid-strike-gmax',
          detailUrl: '',
        ),
      ]);

      final combat = entries.firstWhere(
        (e) => e.name == 'tauros-paldea-combat-breed',
      );
      expect(combat.displayName, 'Paldean Tauros (Combat Breed)');
      expect(
        combat.getDisplayName(languageCode: 'it'),
        'Tauros di Paldea (Combat Breed)',
      );

      final zen = entries.firstWhere((e) => e.name == 'darmanitan-galar-zen');
      expect(zen.displayName, 'Galarian Darmanitan (Zen)');
      expect(
        zen.getDisplayName(languageCode: 'it'),
        'Darmanitan di Galar (Zen)',
      );

      final gmax = entries.firstWhere(
        (e) => e.name == 'urshifu-rapid-strike-gmax',
      );
      expect(gmax.displayName, 'Gigantamax Urshifu (Rapid Strike)');
      expect(
        gmax.getDisplayName(languageCode: 'it'),
        'Urshifu Gigamax (Rapid Strike)',
      );
    });

    test(
      'keeps qualifiers on default-form G-Max and battle variants while preserving distinct species',
      () {
        final entries = PokemonFormClassifier.enrichEntries(const [
          PokemonIndexEntry(
            id: 10226,
            name: 'urshifu-single-strike-gmax',
            detailUrl: '',
          ),
          PokemonIndexEntry(
            id: 10219,
            name: 'toxtricity-amped-gmax',
            detailUrl: '',
          ),
          PokemonIndexEntry(
            id: 10119,
            name: 'zygarde-50-power-construct',
            detailUrl: '',
          ),
          PokemonIndexEntry(id: 474, name: 'porygon-z', detailUrl: ''),
        ]);

        expect(
          entries
              .firstWhere((e) => e.name == 'urshifu-single-strike-gmax')
              .displayName,
          'Gigantamax Urshifu (Single Strike)',
        );
        expect(
          entries
              .firstWhere((e) => e.name == 'toxtricity-amped-gmax')
              .displayName,
          'Gigantamax Toxtricity (Amped)',
        );
        final zygarde = entries.firstWhere(
          (e) => e.name == 'zygarde-50-power-construct',
        );
        expect(zygarde.displayName, 'Zygarde (50 Power Construct)');
        expect(zygarde.formBadgeText, '50 POWER CONSTRUCT');
        expect(
          PokemonFormClassifier.resolveSpeciesSlugPrefix('porygon-z'),
          'porygon-z',
        );
      },
    );

    test(
      'derives battle badges from the parent prefix, not the last token',
      () {
        final entries = PokemonFormClassifier.enrichEntries(const [
          PokemonIndexEntry(
            id: 10235,
            name: 'ogerpon-wellspring-mask',
            detailUrl: '',
          ),
          PokemonIndexEntry(
            id: 10191,
            name: 'urshifu-rapid-strike',
            detailUrl: '',
          ),
          PokemonIndexEntry(id: 10124, name: 'oricorio-pom-pom', detailUrl: ''),
          PokemonIndexEntry(
            id: 10184,
            name: 'toxtricity-low-key',
            detailUrl: '',
          ),
        ]);

        expect(
          entries
              .firstWhere((e) => e.name == 'ogerpon-wellspring-mask')
              .formBadgeText,
          'WELLSPRING MASK',
        );
        expect(
          entries
              .firstWhere((e) => e.name == 'urshifu-rapid-strike')
              .formBadgeText,
          'RAPID STRIKE',
        );
        expect(
          entries.firstWhere((e) => e.name == 'oricorio-pom-pom').formBadgeText,
          'POM POM',
        );
        expect(
          entries
              .firstWhere((e) => e.name == 'toxtricity-low-key')
              .formBadgeText,
          'LOW KEY',
        );
      },
    );

    test('strips the raw parent slug for punctuated species names', () {
      // Synthetic suffixes: no live form uses these exact names, so the test
      // pins the formatting contract for hyphenated species slugs.
      const cases = {
        'mr-mime-test': 'Mr. Mime (Test)',
        'mime-jr-test': 'Mime Jr. (Test)',
        'type-null-test': 'Type: Null (Test)',
      };

      for (final entry in cases.entries) {
        final parent = entry.key.substring(0, entry.key.lastIndexOf('-'));
        expect(
          PokemonDisplayNameFormatter.formatDisplayName(
            name: entry.key,
            parentSpeciesName: parent,
            category: PokemonFormCategory.cosmetic,
          ),
          entry.value,
          reason: entry.key,
        );
      }
    });

    test('keeps all PokeAPI Mega forms without a static blocklist', () {
      final entries = PokemonFormClassifier.enrichEntries(const [
        PokemonIndexEntry(id: 398, name: 'staraptor', detailUrl: ''),
        PokemonIndexEntry(id: 10999, name: 'staraptor-mega', detailUrl: ''),
        PokemonIndexEntry(id: 149, name: 'dragonite', detailUrl: ''),
        PokemonIndexEntry(id: 10998, name: 'dragonite-mega', detailUrl: ''),
      ]);

      expect(entries.map((e) => e.name), [
        'staraptor',
        'staraptor-mega',
        'dragonite',
        'dragonite-mega',
      ]);
      expect(
        entries.firstWhere((e) => e.name == 'staraptor').hasAlternateForms,
        isTrue,
      );
      expect(
        entries
            .firstWhere((e) => e.name == 'dragonite-mega')
            .effectiveIntroductionGeneration,
        9,
      );
    });

    test('an unrecognized form never advertises itself as a form', () {
      final entry = PokemonFormClassifier.enrichEntries(const [
        PokemonIndexEntry(
          id: 11001,
          name: 'futuremon-future-form',
          detailUrl: '',
        ),
      ]).single;

      expect(entry.hasAlternateForms, isFalse);
      expect(entry.availableFormCategories, isEmpty);
    });

    test('attributes later-generation Megas and cross-generation forms', () {
      final cases = <(String, PokemonFormCategory, int, int)>[
        ('venusaur-mega', PokemonFormCategory.mega, 3, 6),
        ('charizard-mega-x', PokemonFormCategory.mega, 6, 6),
        ('absol-mega', PokemonFormCategory.mega, 359, 6),
        ('meowstic-male-mega', PokemonFormCategory.mega, 678, 9),
        ('golurk-mega', PokemonFormCategory.mega, 623, 9),
        ('dragonite-mega', PokemonFormCategory.mega, 149, 9),
        ('slowbro-galar-mega', PokemonFormCategory.mega, 80, 9),
        ('absol-mega-z', PokemonFormCategory.mega, 359, 9),
        ('kyogre-primal', PokemonFormCategory.primal, 382, 6),
        ('dialga-origin', PokemonFormCategory.battleMode, 483, 8),
        ('palkia-origin', PokemonFormCategory.battleMode, 484, 8),
        ('ursaluna-bloodmoon', PokemonFormCategory.battleMode, 901, 9),
        ('greninja-ash', PokemonFormCategory.battleMode, 658, 7),
        ('zygarde-10', PokemonFormCategory.battleMode, 718, 7),
        ('zygarde-50', PokemonFormCategory.battleMode, 718, 6),
        ('necrozma-dusk', PokemonFormCategory.battleMode, 800, 7),
        ('calyrex-ice', PokemonFormCategory.battleMode, 898, 8),
        ('enamorus-therian', PokemonFormCategory.battleMode, 905, 8),
        ('ogerpon-wellspring-mask', PokemonFormCategory.battleMode, 1017, 9),
      ];

      for (final (name, category, parentId, generation) in cases) {
        expect(
          PokemonFormClassifier.resolveIntroductionGeneration(
            name: name,
            category: category,
            parentSpeciesId: parentId,
          ),
          generation,
          reason: name,
        );
      }
    });
  });
}
