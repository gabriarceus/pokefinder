import 'package:dartz/dartz.dart';
import 'package:en_logger/en_logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/1_presentation/pages/detail/widgets/form_selection_bottom_sheet.dart';
import 'package:pokefinder/src/1_presentation/theme/readable_color.dart';
import 'package:pokefinder/src/1_presentation/widgets/detail/type_color_scheme.dart';
import 'package:pokefinder/src/2_application/bloc/detail_bloc/detail_bloc.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '../fixtures/pokemon_fixture.dart';
import '../helpers/pump_app.dart';

class _MockPokemonBloc extends Mock implements PokemonDetailBloc {}

class _MockPokemonRepository extends Mock implements IPokemonRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(PokemonName('bulbasaur'));
    registerFallbackValue(
      SelectPokemonFormEvent(const PokemonForm(name: 'fallback', url: '')),
    );
  });

  late _MockPokemonBloc bloc;

  setUp(() {
    bloc = _MockPokemonBloc();
    when(() => bloc.stream).thenAnswer((_) => const Stream.empty());
    when(() => bloc.close()).thenAnswer((_) async {});
  });

  tearDown(() {
    bloc.close();
  });

  Future<void> pumpSheet(
    WidgetTester tester, {
    PokemonDetailBloc? detailBloc,
    Locale locale = const Locale('en'),
    Size? size,
    double textScale = 1.0,
  }) {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }
    return tester.pumpApp(
      locale: locale,
      builder: textScale == 1.0
          ? null
          : (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
      home: Scaffold(
        body: BlocProvider<PokemonDetailBloc>.value(
          value: detailBloc ?? bloc,
          child: FormSelectionBottomSheet(
            showShiny: false,
            onShinyChanged: (_) {},
          ),
        ),
      ),
    );
  }

  testWidgets(
    'clears the failure without refetching the form that failed to load',
    (tester) async {
      final repository = _MockPokemonRepository();
      const forms = [
        PokemonForm(name: 'venusaur', url: 'form/3/'),
        PokemonForm(name: 'venusaur-mega', url: 'form/10033/'),
        PokemonForm(name: 'venusaur-gmax', url: 'form/10034/'),
      ];
      final base = buildPokemon(id: 3, name: 'venusaur', forms: forms);
      final mega = buildPokemon(
        id: 10033,
        name: 'venusaur-mega',
        type1: PokemonType.fire,
        forms: forms,
      );
      when(() => repository.getPokemon(any())).thenAnswer((invocation) async {
        final name = (invocation.positionalArguments.first as PokemonName)
            .rightOrCrash();
        return switch (name) {
          'venusaur' => right(base),
          'venusaur-mega' => right(mega),
          _ => left(const NetworkUnavailableFailure()),
        };
      });
      when(
        () => repository.getEncounters(any()),
      ).thenAnswer((_) async => const Right(<PokemonEncounter>[]));

      final detailBloc = PokemonDetailBloc(repository, EnLogger());
      addTearDown(detailBloc.close);
      await pumpSheet(tester, detailBloc: detailBloc);

      detailBloc.add(const FetchPokemonEvent('venusaur'));
      await tester.pumpAndSettle();

      detailBloc.add(SelectPokemonFormEvent(forms[1]));
      await tester.pumpAndSettle();

      // The accent color follows the loaded form's live type (Fire).
      final expectedAccent = TypeColorScheme.getColorFromType(
        PokemonType.fire,
      ).readableOn(Brightness.light);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.check_circle)).color,
        expectedAccent,
      );

      detailBloc.add(SelectPokemonFormEvent(forms[2]));
      await tester.pumpAndSettle();

      expect(
        find.text('No internet connection. Please check your network.'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      final state = detailBloc.state;
      expect(state, isA<PokemonDetailSuccess>());
      expect((state as PokemonDetailSuccess).formFailure, isNull);
      // The form that was already loaded stays selected.
      expect(state.pokemon.name, 'venusaur-mega');
      // Only the initial fetch requested the default form.
      verify(() => repository.getPokemon(PokemonName('venusaur'))).called(1);
      verify(
        () => repository.getPokemon(PokemonName('venusaur-gmax')),
      ).called(1);
    },
  );

  testWidgets(
    'renders the failure banner and rollback actions at 2.0x in Italian',
    (tester) async {
      const failedForm = PokemonForm(
        name: 'venusaur-gmax-gigantamax-special-form',
        url: 'form/10034/',
      );
      final pokemon = buildPokemon(
        name: 'venusaur',
        forms: [
          const PokemonForm(name: 'venusaur', url: 'form/3/'),
          failedForm,
        ],
      );
      when(() => bloc.state).thenReturn(
        PokemonDetailSuccess(
          pokemon: pokemon,
          formFailure: const NetworkUnavailableFailure(),
          failedForm: failedForm,
        ),
      );

      await pumpSheet(
        tester,
        locale: const Locale('it'),
        size: const Size(320, 568),
        textScale: 2.0,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Riprova'), findsOneWidget);
      expect(find.text('Annulla'), findsOneWidget);

      final retry = find.widgetWithText(TextButton, 'Riprova');
      final rollback = find.widgetWithText(TextButton, 'Annulla');
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      verify(() => bloc.add(SelectPokemonFormEvent(failedForm))).called(1);

      await tester.ensureVisible(rollback);
      await tester.pumpAndSettle();
      await tester.tap(rollback);
      verify(() => bloc.add(const ClearPokemonFormFailureEvent())).called(1);
    },
  );

  testWidgets('renders long form names without overflow at 2.0 text scale', (
    tester,
  ) async {
    const longForm = PokemonForm(
      name: 'venusaur-gmax-gigantamax-special-form',
      url: 'form/10034/',
    );
    final pokemon = buildPokemon(
      name: 'venusaur',
      forms: [
        const PokemonForm(name: 'venusaur', url: 'form/3/'),
        longForm,
      ],
    );
    when(() => bloc.state).thenReturn(PokemonDetailSuccess(pokemon: pokemon));

    await pumpSheet(tester, size: const Size(320, 568), textScale: 2.0);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });
}
