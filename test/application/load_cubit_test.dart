import 'dart:async';

import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_cubit.dart';
import 'package:pokefinder/src/2_application/bloc/load_cubit/load_state.dart';
import 'package:pokefinder/src/3_domain/domain.dart';

class _MockEnLogger extends Mock implements EnLogger {}

void main() {
  late _MockEnLogger logger;
  late LoadCubit<int> cubit;
  late Result<int, PokemonFailure> result;

  setUp(() {
    logger = _MockEnLogger();
    result = const Ok(7);
    cubit = LoadCubit(() async => result, logger);
  });

  tearDown(() => cubit.close());

  test('starts in progress', () {
    expect(cubit.state, const LoadInProgress<int>());
  });

  test('load emits in progress then success', () async {
    final emitted = <LoadState<int>>[];
    final subscription = cubit.stream.listen(emitted.add);

    await cubit.load();
    await pumpEventQueue();
    await subscription.cancel();

    expect(emitted, [const LoadInProgress<int>(), const LoadSuccess(7)]);
  });

  test('load emits the failure and logs it', () async {
    result = const Err(NetworkUnavailableFailure());

    await cubit.load();

    expect(cubit.state, const LoadFailure<int>(NetworkUnavailableFailure()));
    verify(() => logger.error(any(), prefix: any(named: 'prefix'))).called(1);
  });

  test('load after a failure recovers', () async {
    result = const Err(NetworkUnavailableFailure());
    await cubit.load();
    result = const Ok(7);

    await cubit.load();

    expect(cubit.state, const LoadSuccess(7));
  });

  test('a stale load cannot overwrite a newer result', () async {
    final stale = Completer<Result<int, PokemonFailure>>();
    final fresh = Completer<Result<int, PokemonFailure>>();
    var calls = 0;
    cubit = LoadCubit(() => ++calls == 1 ? stale.future : fresh.future, logger);

    final first = cubit.load();
    final second = cubit.load();

    fresh.complete(const Ok(7));
    await second;
    expect(cubit.state, const LoadSuccess(7));

    stale.complete(const Err(NetworkUnavailableFailure()));
    await first;
    expect(cubit.state, const LoadSuccess(7));
  });

  test('load after close returns without emitting', () async {
    await cubit.close();

    await cubit.load();

    expect(cubit.state, isA<LoadInProgress<int>>());
  });
}
