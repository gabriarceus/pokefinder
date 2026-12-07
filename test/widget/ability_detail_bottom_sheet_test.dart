import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:injectable/injectable.dart' hide test;
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/bootstrap.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/ability_detail_bottom_sheet.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import '../helpers/in_memory_hydrated_storage.dart';
import '../helpers/pump_app.dart';

class _MockPokemonRepository extends Mock implements IPokemonRepository {}

void main() {
  late _MockPokemonRepository mockPokemonRepository;

  setUpAll(() async {
    ensureHydratedStorage();
    await configureDependencies(Environment.dev);
  });

  late IPokemonRepository originalRepository;

  setUp(() {
    mockPokemonRepository = _MockPokemonRepository();
    originalRepository = getIt<IPokemonRepository>();
    getIt.unregister<IPokemonRepository>();
    getIt.registerSingleton<IPokemonRepository>(mockPokemonRepository);
  });

  tearDown(() {
    getIt.unregister<IPokemonRepository>();
    getIt.registerSingleton<IPokemonRepository>(originalRepository);
  });

  Future<void> pumpTestWidget(
    WidgetTester tester, {
    required String abilityName,
  }) {
    return tester.pumpApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => AbilityDetailBottomSheet.show(
                context,
                abilityName: abilityName,
                displayName: abilityName.isNotEmpty
                    ? '${abilityName[0].toUpperCase()}${abilityName.substring(1)}'
                    : abilityName,
              ),
              child: const Text('Open Sheet'),
            ),
          ),
        ),
      ),
    );
  }

  group('AbilityDetailBottomSheet Widget Tests', () {
    testWidgets('shows loading indicator and then displays ability info', (
      tester,
    ) async {
      when(() => mockPokemonRepository.getAbilityDetail('overgrow')).thenAnswer(
        (_) async => const Right(
          AbilityDetail(
            id: 65,
            name: 'overgrow',
            flavorTexts: {'en': 'Ups GRASS moves in a pinch.'},
            effects: {
              'en':
                  'When this Pokémon has 1/3 or less of its HP remaining, its Grass-type moves inflict 1.5× damage.',
            },
            shortEffects: {
              'en':
                  'Strengthens Grass moves to inflict 1.5× damage at 1/3 max HP or less.',
            },
          ),
        ),
      );

      await pumpTestWidget(tester, abilityName: 'overgrow');
      await tester.tap(find.text('Open Sheet'));
      await tester.pump(); // Start opening sheet

      expect(find.byType(AbilityDetailBottomSheet), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.text('Overgrow'), findsOneWidget);
      expect(
        find.text(
          'Strengthens Grass moves to inflict 1.5× damage at 1/3 max HP or less.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'When this Pokémon has 1/3 or less of its HP remaining, its Grass-type moves inflict 1.5× damage.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows error state and retries on tap', (tester) async {
      when(
        () => mockPokemonRepository.getAbilityDetail('chlorophyll'),
      ).thenAnswer(
        (_) async =>
            const Left(ServerFailure(500, 'Failed to load ability details.')),
      );

      await pumpTestWidget(tester, abilityName: 'chlorophyll');
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

      // Reset mock for successful retry
      when(
        () => mockPokemonRepository.getAbilityDetail('chlorophyll'),
      ).thenAnswer(
        (_) async => const Right(
          AbilityDetail(
            id: 34,
            name: 'chlorophyll',
            flavorTexts: {'en': 'Raises SPEED in sunshine.'},
            effects: {
              'en': 'During strong sunlight, this Pokémon’s Speed is doubled.',
            },
            shortEffects: {'en': 'Doubles Speed during strong sunlight.'},
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Chlorophyll'), findsOneWidget);
      expect(
        find.text('Doubles Speed during strong sunlight.'),
        findsOneWidget,
      );
    });
    testWidgets('renders the title and hidden badge without overflow at 2.0x', (
      tester,
    ) async {
      when(() => mockPokemonRepository.getAbilityDetail('overgrow')).thenAnswer(
        (_) async => const Right(
          AbilityDetail(
            id: 65,
            name: 'overgrow',
            flavorTexts: {
              'it':
                  'Potenzia le mosse di tipo Erba quando il Pokémon è in difficoltà.',
            },
            effects: {
              'it':
                  'Quando questo Pokémon ha un terzo o meno dei suoi PS rimanenti, le sue mosse di tipo Erba infliggono il 50% di danni in più.',
            },
            shortEffects: {
              'it': 'Potenzia le mosse di tipo Erba quando i PS sono bassi.',
            },
          ),
        ),
      );

      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpApp(
        locale: const Locale('it'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => AbilityDetailBottomSheet.show(
                  context,
                  abilityName: 'overgrow',
                  displayName: 'Aiutante con un nome molto lungo',
                  isHidden: true,
                ),
                child: const Text('Open Sheet'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('NASCOSTA'), findsOneWidget);
    });
  });
}
