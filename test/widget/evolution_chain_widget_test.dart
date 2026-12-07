import 'package:dartz/dartz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart' hide test;
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:pokefinder/bootstrap.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/evolution_chain_widget.dart';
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

  const sampleLinearChain = EvolutionChain(
    id: 1,
    root: EvolutionNode(
      speciesId: 1,
      speciesName: 'bulbasaur',
      speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/1/',
      spriteUrl: 'https://example.com/1.png',
      evolvesTo: [
        EvolutionNode(
          speciesId: 2,
          speciesName: 'ivysaur',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/2/',
          spriteUrl: 'https://example.com/2.png',
          triggers: [
            EvolutionTriggerDetail(
              triggerType: EvolutionTriggerType.levelUp,
              minLevel: 16,
            ),
          ],
          evolvesTo: [
            EvolutionNode(
              speciesId: 3,
              speciesName: 'venusaur',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/3/',
              spriteUrl: 'https://example.com/3.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.levelUp,
                  minLevel: 32,
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );

  const sampleBranchedChain = EvolutionChain(
    id: 67,
    root: EvolutionNode(
      speciesId: 133,
      speciesName: 'eevee',
      speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/133/',
      spriteUrl: 'https://example.com/133.png',
      evolvesTo: [
        EvolutionNode(
          speciesId: 134,
          speciesName: 'vaporeon',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/134/',
          spriteUrl: 'https://example.com/134.png',
          triggers: [
            EvolutionTriggerDetail(
              triggerType: EvolutionTriggerType.useItem,
              item: 'water-stone',
            ),
          ],
        ),
        EvolutionNode(
          speciesId: 135,
          speciesName: 'jolteon',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/135/',
          spriteUrl: 'https://example.com/135.png',
          triggers: [
            EvolutionTriggerDetail(
              triggerType: EvolutionTriggerType.useItem,
              item: 'thunder-stone',
            ),
          ],
        ),
      ],
    ),
  );

  Future<void> pumpChain(
    WidgetTester tester, {
    required String chainUrl,
    required String currentPokemon,
  }) {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: SingleChildScrollView(
              child: EvolutionChainWidget(
                evolutionChainUrl: chainUrl,
                currentSpeciesName: currentPokemon,
                typeColor: Colors.green,
                textColor: Colors.black,
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/pokemon/:name',
          builder: (context, state) =>
              Scaffold(body: Text('Pokemon: ${state.pathParameters['name']}')),
        ),
      ],
    );

    return tester.pumpApp(router: router);
  }

  group('EvolutionChainWidget Widget Tests', () {
    testWidgets(
      'renders linear evolution chain with trigger levels and navigates on tap',
      (tester) async {
        when(
          () => mockPokemonRepository.getEvolutionChain(
            'https://pokeapi.co/api/v2/evolution-chain/1/',
          ),
        ).thenAnswer((_) async => const Right(sampleLinearChain));

        await mockNetworkImagesFor(() async {
          await pumpChain(
            tester,
            chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/1/',
            currentPokemon: 'bulbasaur',
          );
          await tester.pumpAndSettle();

          expect(find.text('Bulbasaur'), findsOneWidget);
          expect(find.text('Ivysaur'), findsOneWidget);
          expect(find.text('Venusaur'), findsOneWidget);
          expect(find.text('Lv. 16'), findsOneWidget);
          expect(find.text('Lv. 32'), findsOneWidget);

          // Tap Ivysaur to navigate
          await tester.tap(find.text('Ivysaur'));
          await tester.pumpAndSettle();

          expect(find.text('Pokemon: ivysaur'), findsOneWidget);
        });
      },
    );

    testWidgets('renders branched evolution chain with item triggers', (
      tester,
    ) async {
      when(
        () => mockPokemonRepository.getEvolutionChain(
          'https://pokeapi.co/api/v2/evolution-chain/67/',
        ),
      ).thenAnswer((_) async => const Right(sampleBranchedChain));

      await mockNetworkImagesFor(() async {
        await pumpChain(
          tester,
          chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/67/',
          currentPokemon: 'eevee',
        );
        await tester.pumpAndSettle();

        expect(find.text('Eevee'), findsOneWidget);
        expect(find.text('Vaporeon'), findsOneWidget);
        expect(find.text('Jolteon'), findsOneWidget);
        expect(find.text('Use Water Stone'), findsOneWidget);
        expect(find.text('Use Thunder Stone'), findsOneWidget);
      });
    });

    testWidgets('renders error state and retries on tap', (tester) async {
      when(
        () => mockPokemonRepository.getEvolutionChain(
          'https://pokeapi.co/api/v2/evolution-chain/1/',
        ),
      ).thenAnswer(
        (_) async => const Left(ServerFailure(500, 'Error loading chain')),
      );

      await mockNetworkImagesFor(() async {
        await pumpChain(
          tester,
          chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/1/',
          currentPokemon: 'bulbasaur',
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
        expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

        // Reset mock to success for retry
        when(
          () => mockPokemonRepository.getEvolutionChain(
            'https://pokeapi.co/api/v2/evolution-chain/1/',
          ),
        ).thenAnswer((_) async => const Right(sampleLinearChain));

        await tester.tap(find.byIcon(Icons.refresh_rounded));
        await tester.pumpAndSettle();

        expect(find.text('Bulbasaur'), findsOneWidget);
        expect(find.text('Ivysaur'), findsOneWidget);
      });
    });

    testWidgets('reloads the chain when the evolution chain URL changes', (
      tester,
    ) async {
      const linearUrl = 'https://pokeapi.co/api/v2/evolution-chain/1/';
      const branchedUrl = 'https://pokeapi.co/api/v2/evolution-chain/67/';
      when(
        () => mockPokemonRepository.getEvolutionChain(linearUrl),
      ).thenAnswer((_) async => const Right(sampleLinearChain));
      when(
        () => mockPokemonRepository.getEvolutionChain(branchedUrl),
      ).thenAnswer((_) async => const Right(sampleBranchedChain));

      final url = ValueNotifier<String>(linearUrl);

      await mockNetworkImagesFor(() async {
        await tester.pumpApp(
          home: ValueListenableBuilder<String>(
            valueListenable: url,
            builder: (context, value, _) => Scaffold(
              body: SingleChildScrollView(
                child: EvolutionChainWidget(
                  evolutionChainUrl: value,
                  currentSpeciesName: 'bulbasaur',
                  typeColor: Colors.green,
                  textColor: Colors.black,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Venusaur'), findsOneWidget);

        // Without the `ValueKey`, the provider would keep the old cubit and
        // still show the Bulbasaur chain.
        url.value = branchedUrl;
        await tester.pumpAndSettle();

        expect(find.text('Jolteon'), findsOneWidget);
        expect(find.text('Venusaur'), findsNothing);
      });
    });

    testWidgets(
      'exposes proper semantics for current and non-current pokemon nodes',
      (tester) async {
        when(
          () => mockPokemonRepository.getEvolutionChain(
            'https://pokeapi.co/api/v2/evolution-chain/1/',
          ),
        ).thenAnswer((_) async => const Right(sampleLinearChain));

        await mockNetworkImagesFor(() async {
          await pumpChain(
            tester,
            chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/1/',
            currentPokemon: 'bulbasaur',
          );
          await tester.pumpAndSettle();

          // Bulbasaur is the current pokemon
          final currentSemantics = tester.getSemantics(find.text('Bulbasaur'));
          expect(currentSemantics.label, 'Bulbasaur, Current Pokémon');

          // Ivysaur is not current: an exact label proves the node text is
          // not announced twice.
          final nextSemantics = tester.getSemantics(find.text('Ivysaur'));
          expect(nextSemantics.label, 'Ivysaur');
          // `excludeSemantics` must not drop the tap action of non-current
          // nodes, or screen readers could not open them.
          expect(
            nextSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );
          expect(
            currentSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
            isFalse,
          );
        });
      },
    );

    testWidgets('navigates to the default form slug of a suffix species', (
      tester,
    ) async {
      const chain = EvolutionChain(
        id: 338,
        root: EvolutionNode(
          speciesId: 680,
          speciesName: 'doublade',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/680/',
          spriteUrl: 'https://example.com/680.png',
          evolvesTo: [
            EvolutionNode(
              speciesId: 681,
              speciesName: 'aegislash',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/681/',
              spriteUrl: 'https://example.com/681.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.useItem,
                  item: 'dusk-stone',
                ),
              ],
            ),
          ],
        ),
      );
      when(
        () => mockPokemonRepository.getEvolutionChain(
          'https://pokeapi.co/api/v2/evolution-chain/338/',
        ),
      ).thenAnswer((_) async => const Right(chain));

      await mockNetworkImagesFor(() async {
        await pumpChain(
          tester,
          chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/338/',
          currentPokemon: 'doublade',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Aegislash'));
        await tester.pumpAndSettle();
      });

      // `/pokemon/aegislash` 404s: the default form resource is
      // `aegislash-shield`.
      expect(find.text('Pokemon: aegislash-shield'), findsOneWidget);
    });

    testWidgets('keeps every Stage 3 descendant when the root branches', (
      tester,
    ) async {
      const chain = EvolutionChain(
        id: 138,
        root: EvolutionNode(
          speciesId: 265,
          speciesName: 'wurmple',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/265/',
          spriteUrl: 'https://example.com/265.png',
          evolvesTo: [
            EvolutionNode(
              speciesId: 266,
              speciesName: 'silcoon',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/266/',
              spriteUrl: 'https://example.com/266.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.levelUp,
                  minLevel: 7,
                ),
              ],
              evolvesTo: [
                EvolutionNode(
                  speciesId: 267,
                  speciesName: 'beautifly',
                  speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/267/',
                  spriteUrl: 'https://example.com/267.png',
                  triggers: [
                    EvolutionTriggerDetail(
                      triggerType: EvolutionTriggerType.levelUp,
                      minLevel: 10,
                    ),
                  ],
                ),
              ],
            ),
            EvolutionNode(
              speciesId: 268,
              speciesName: 'cascoon',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/268/',
              spriteUrl: 'https://example.com/268.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.levelUp,
                  minLevel: 7,
                ),
              ],
              evolvesTo: [
                EvolutionNode(
                  speciesId: 269,
                  speciesName: 'dustox',
                  speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/269/',
                  spriteUrl: 'https://example.com/269.png',
                  triggers: [
                    EvolutionTriggerDetail(
                      triggerType: EvolutionTriggerType.levelUp,
                      minLevel: 10,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      when(
        () => mockPokemonRepository.getEvolutionChain(
          'https://pokeapi.co/api/v2/evolution-chain/138/',
        ),
      ).thenAnswer((_) async => const Right(chain));

      await mockNetworkImagesFor(() async {
        await pumpChain(
          tester,
          chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/138/',
          currentPokemon: 'wurmple',
        );
        await tester.pumpAndSettle();

        expect(find.text('Silcoon'), findsOneWidget);
        expect(find.text('Beautifly'), findsOneWidget);
        expect(find.text('Cascoon'), findsOneWidget);
        expect(find.text('Dustox'), findsOneWidget);
      });
    });

    testWidgets('keeps a branching Stage 3 descendant from a branching root', (
      tester,
    ) async {
      const chain = EvolutionChain(
        id: 407,
        root: EvolutionNode(
          speciesId: 840,
          speciesName: 'applin',
          speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/840/',
          spriteUrl: 'https://example.com/840.png',
          evolvesTo: [
            EvolutionNode(
              speciesId: 841,
              speciesName: 'flapple',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/841/',
              spriteUrl: 'https://example.com/841.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.useItem,
                  item: 'tart-apple',
                ),
              ],
            ),
            EvolutionNode(
              speciesId: 842,
              speciesName: 'appletun',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/842/',
              spriteUrl: 'https://example.com/842.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.useItem,
                  item: 'sweet-apple',
                ),
              ],
            ),
            EvolutionNode(
              speciesId: 1011,
              speciesName: 'dipplin',
              speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/1011/',
              spriteUrl: 'https://example.com/1011.png',
              triggers: [
                EvolutionTriggerDetail(
                  triggerType: EvolutionTriggerType.useItem,
                  item: 'syrupy-apple',
                ),
              ],
              evolvesTo: [
                EvolutionNode(
                  speciesId: 1019,
                  speciesName: 'hydrapple',
                  speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/1019/',
                  spriteUrl: 'https://example.com/1019.png',
                  triggers: [
                    EvolutionTriggerDetail(
                      triggerType: EvolutionTriggerType.levelUp,
                      knownMove: 'dragon-cheer',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      when(
        () => mockPokemonRepository.getEvolutionChain(
          'https://pokeapi.co/api/v2/evolution-chain/407/',
        ),
      ).thenAnswer((_) async => const Right(chain));

      await mockNetworkImagesFor(() async {
        await pumpChain(
          tester,
          chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/407/',
          currentPokemon: 'applin',
        );
        await tester.pumpAndSettle();

        expect(find.text('Dipplin'), findsOneWidget);
        expect(find.text('Hydrapple'), findsOneWidget);
      });
    });

    testWidgets(
      'formats hyphenated species names with official display names',
      (tester) async {
        const chain = EvolutionChain(
          id: 37,
          root: EvolutionNode(
            speciesId: 439,
            speciesName: 'mime-jr',
            speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/439/',
            spriteUrl: 'https://example.com/439.png',
            evolvesTo: [
              EvolutionNode(
                speciesId: 122,
                speciesName: 'mr-mime',
                speciesUrl: 'https://pokeapi.co/api/v2/pokemon-species/122/',
                spriteUrl: 'https://example.com/122.png',
                triggers: [
                  EvolutionTriggerDetail(
                    triggerType: EvolutionTriggerType.levelUp,
                    knownMove: 'mimic',
                  ),
                ],
              ),
            ],
          ),
        );
        when(
          () => mockPokemonRepository.getEvolutionChain(
            'https://pokeapi.co/api/v2/evolution-chain/37/',
          ),
        ).thenAnswer((_) async => const Right(chain));

        await mockNetworkImagesFor(() async {
          await pumpChain(
            tester,
            chainUrl: 'https://pokeapi.co/api/v2/evolution-chain/37/',
            currentPokemon: 'mime-jr',
          );
          await tester.pumpAndSettle();

          expect(find.text('Mime Jr.'), findsOneWidget);
          expect(find.text('Mr. Mime'), findsOneWidget);
          expect(find.text('Mr-mime'), findsNothing);
        });
      },
    );
  });
}
