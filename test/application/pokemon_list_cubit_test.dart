import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/2_application/bloc/pokemon_list_cubit/pokemon_list_cubit.dart';
import 'package:pokefinder/src/2_application/bloc/pokemon_load/pokemon_load.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

import '../fixtures/pokemon_fixture.dart';

class _MockEnLogger extends Mock implements EnLogger {}

class _MockPokemonRepository extends Mock implements IPokemonRepository {}

void main() {
  late _MockPokemonRepository repository;
  late PokemonListCubit cubit;

  setUpAll(() => registerFallbackValue(PokemonName('bulbasaur')));

  setUp(() {
    repository = _MockPokemonRepository();
    cubit = PokemonListCubit(_MockEnLogger(), repository);
  });

  tearDown(() => cubit.close());

  /// Answers `getPokemon` with the [results] entry of each requested name.
  void stubPokemon(Map<String, Either<PokemonFailure, Pokemon>> results) {
    when(() => repository.getPokemon(any())).thenAnswer(
      (invocation) async =>
          results[(invocation.positionalArguments.first as PokemonName)
              .rightOrCrash()]!,
    );
  }

  test('loads every name in order; one failure leaves the others', () async {
    final bulbasaur = buildPokemon();
    stubPokemon({
      'bulbasaur': right(bulbasaur),
      'mew': left(const NetworkUnavailableFailure('offline')),
    });

    cubit.load(['bulbasaur', 'mew']);
    expect(cubit.state, [const PokemonLoading(), const PokemonLoading()]);
    await pumpEventQueue();

    expect(cubit.state, [
      PokemonLoaded(bulbasaur),
      const PokemonLoadFailed(NetworkUnavailableFailure('offline')),
    ]);
  });

  test('retry reloads only the failed entry', () async {
    final bulbasaur = buildPokemon();
    stubPokemon({
      'bulbasaur': left(const NetworkUnavailableFailure('offline')),
    });
    cubit.load(['bulbasaur']);
    await pumpEventQueue();

    stubPokemon({'bulbasaur': right(bulbasaur)});
    cubit.retry(0);
    await pumpEventQueue();

    expect(cubit.state, [PokemonLoaded(bulbasaur)]);
    verify(() => repository.getPokemon(any())).called(2);
  });

  test('a result for a replaced list is dropped', () async {
    final pending = Completer<Either<PokemonFailure, Pokemon>>();
    final mew = buildPokemon(id: 151, name: 'mew');
    when(() => repository.getPokemon(any())).thenAnswer((invocation) {
      final name = (invocation.positionalArguments.first as PokemonName)
          .rightOrCrash();
      return name == 'mew' ? Future.value(right(mew)) : pending.future;
    });

    cubit.load(['bulbasaur']);
    cubit.load(['mew']);
    await pumpEventQueue();
    pending.complete(right(buildPokemon()));
    await pumpEventQueue();

    expect(cubit.state, [PokemonLoaded(mew)]);
  });

  test('a stale retry cannot overwrite a newer result', () async {
    final stale = Completer<Either<PokemonFailure, Pokemon>>();
    final fresh = Completer<Either<PokemonFailure, Pokemon>>();
    var calls = 0;
    when(
      () => repository.getPokemon(any()),
    ).thenAnswer((_) => ++calls == 1 ? stale.future : fresh.future);
    final bulbasaur = buildPokemon();

    cubit.load(['bulbasaur']);
    cubit.retry(0);

    stale.complete(left(const NetworkUnavailableFailure('offline')));
    await pumpEventQueue();
    expect(cubit.state, [const PokemonLoading()]);

    fresh.complete(right(bulbasaur));
    await pumpEventQueue();
    expect(cubit.state, [PokemonLoaded(bulbasaur)]);
  });

  test(
    'a stale result after removing and re-adding a name is dropped',
    () async {
      final stale = Completer<Either<PokemonFailure, Pokemon>>();
      final fresh = Completer<Either<PokemonFailure, Pokemon>>();
      var calls = 0;
      when(
        () => repository.getPokemon(any()),
      ).thenAnswer((_) => ++calls == 1 ? stale.future : fresh.future);
      final bulbasaur = buildPokemon();

      cubit.load(['bulbasaur']);
      cubit.load(const []);
      cubit.load(['bulbasaur']);

      fresh.complete(right(bulbasaur));
      await pumpEventQueue();
      expect(cubit.state, [PokemonLoaded(bulbasaur)]);

      stale.complete(left(const NetworkUnavailableFailure('offline')));
      await pumpEventQueue();

      expect(cubit.state, [PokemonLoaded(bulbasaur)]);
    },
  );

  test('a completion for a removed name does not emit', () async {
    final pending = Completer<Either<PokemonFailure, Pokemon>>();
    final mew = buildPokemon(id: 151, name: 'mew');
    when(() => repository.getPokemon(any())).thenAnswer((invocation) {
      final name = (invocation.positionalArguments.first as PokemonName)
          .rightOrCrash();
      return name == 'mew' ? Future.value(right(mew)) : pending.future;
    });

    final emitted = <List<PokemonLoad>>[];
    final subscription = cubit.stream.listen(emitted.add);

    cubit.load(['bulbasaur']);
    cubit.load(['mew']);
    await pumpEventQueue();
    final emitsBefore = emitted.length;

    pending.complete(right(buildPokemon()));
    await pumpEventQueue();
    await subscription.cancel();

    expect(emitted.length, emitsBefore);
    expect(cubit.state, [PokemonLoaded(mew)]);
  });

  test(
    'reordering or removing names keeps their results without reloading',
    () async {
      final bulbasaur = buildPokemon();
      final mew = buildPokemon(id: 151, name: 'mew');
      stubPokemon({'bulbasaur': right(bulbasaur), 'mew': right(mew)});
      cubit.load(['bulbasaur', 'mew']);
      await pumpEventQueue();
      clearInteractions(repository);

      cubit.load(['mew', 'bulbasaur']);
      expect(cubit.state, [PokemonLoaded(mew), PokemonLoaded(bulbasaur)]);
      cubit.load(['mew']);
      await pumpEventQueue();

      expect(cubit.state, [PokemonLoaded(mew)]);
      verifyNever(() => repository.getPokemon(any()));
    },
  );
}
