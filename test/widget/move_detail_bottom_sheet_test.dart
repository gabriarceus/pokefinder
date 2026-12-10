import 'package:dartz/dartz.dart';
import 'package:en_logger/en_logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/move_detail_bottom_sheet.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import '../helpers/pump_app.dart';

class _MockPokemonRepository extends Mock implements IPokemonRepository {}

class _MockEnLogger extends Mock implements EnLogger {}

void main() {
  late _MockPokemonRepository repository;
  late _MockEnLogger logger;

  setUp(() {
    repository = _MockPokemonRepository();
    logger = _MockEnLogger();

    final getIt = GetIt.instance;
    if (getIt.isRegistered<EnLogger>()) {
      getIt.unregister<EnLogger>();
    }
    if (getIt.isRegistered<IPokemonRepository>()) {
      getIt.unregister<IPokemonRepository>();
    }
    getIt.registerSingleton<IPokemonRepository>(repository);
    getIt.registerSingleton<EnLogger>(logger);
  });

  tearDown(() {
    final getIt = GetIt.instance;
    if (getIt.isRegistered<IPokemonRepository>()) {
      getIt.unregister<IPokemonRepository>();
    }
    if (getIt.isRegistered<EnLogger>()) {
      getIt.unregister<EnLogger>();
    }
  });

  testWidgets(
    'MoveDetailBottomSheet renders error message and retry button on failure',
    (tester) async {
      const failure = NetworkUnavailableFailure();
      when(
        () => repository.getMoveDetail(any()),
      ).thenAnswer((_) async => left(failure));

      await tester.pumpApp(
        home: const Scaffold(
          body: MoveDetailBottomSheet(
            moveName: 'tackle',
            capitalizedName: 'Tackle',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify error message is rendered
      expect(
        find.text('No internet connection. Please check your network.'),
        findsOneWidget,
      );

      // Verify Retry button is rendered and tapping it calls the use case again
      final retryFinder = find.widgetWithText(TextButton, 'Retry');
      expect(retryFinder, findsOneWidget);
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();

      verify(() => repository.getMoveDetail('tackle')).called(2);
    },
  );

  testWidgets('renders badged stats and normalized effect at 2.0x in Italian', (
    tester,
  ) async {
    when(() => repository.getMoveDetail(any())).thenAnswer(
      (_) async => right(
        const MoveDetail(
          id: 33,
          name: 'tackle',
          accuracy: 100,
          power: 40,
          pp: 35,
          type: PokemonType.normal,
          damageClass: DamageClass.physical,
          flavorTexts: {
            'it': 'Un attacco fisico molto lungo\n\ncon   righe\tseparate.',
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
      home: const Scaffold(
        body: MoveDetailBottomSheet(
          moveName: 'tackle',
          capitalizedName: 'Azione',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Tipo'), findsOneWidget);
    expect(find.text('Categoria'), findsOneWidget);
    expect(
      find.text('Un attacco fisico molto lungo con righe separate.'),
      findsOneWidget,
    );
  });

  testWidgets('falls back to English when localized flavor text is empty', (
    tester,
  ) async {
    when(() => repository.getMoveDetail(any())).thenAnswer(
      (_) async => right(
        const MoveDetail(
          id: 33,
          name: 'tackle',
          accuracy: 100,
          power: 40,
          pp: 35,
          type: PokemonType.normal,
          damageClass: DamageClass.physical,
          flavorTexts: {'it': '   ', 'en': 'A physical attack.'},
        ),
      ),
    );

    await tester.pumpApp(
      locale: const Locale('it'),
      home: const Scaffold(
        body: MoveDetailBottomSheet(
          moveName: 'tackle',
          capitalizedName: 'Azione',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A physical attack.'), findsOneWidget);
  });
}
