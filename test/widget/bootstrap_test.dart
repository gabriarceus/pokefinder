import 'dart:async';

import 'package:en_logger/en_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:injectable/injectable.dart' hide test;
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pokefinder/bootstrap.dart';
import 'package:pokefinder/main.dart';
import 'package:pokefinder/src/1_presentation/pages/startup_error/startup_error_page.dart';
import 'package:pokefinder/src/2_application/application.dart';
import 'package:pokefinder/src/3_domain/domain.dart';
import 'package:pokefinder/src/4_repository/repositories/mock_pokemon_repository.dart';
import 'package:pokefinder/src/4_repository/repositories/pokemon_repository_impl.dart';

import '../helpers/in_memory_hydrated_storage.dart';

void main() {
  group('bootstrap startup and error recovery', () {
    testWidgets('renders StartupErrorApp when storage initialization throws', (
      tester,
    ) async {
      final previousDebugPrint = debugPrint;
      debugPrint = (_, {wrapWidth}) {};
      addTearDown(() => debugPrint = previousDebugPrint);

      Widget? renderedApp;

      await bootstrap(
        then: () => const Text('App Started'),
        initializeStorage: () async {
          throw Exception('Failed to access documents directory');
        },
        appRunner: (widget) {
          renderedApp = widget;
        },
      );

      expect(renderedApp, isNotNull);
      expect(renderedApp, isA<StartupErrorApp>());

      await tester.pumpWidget(renderedApp!);
      await tester.pumpAndSettle();

      expect(find.byType(StartupErrorPage), findsOneWidget);
      expect(find.text('Startup Failed'), findsOneWidget);
      expect(
        find.textContaining('Failed to access documents directory'),
        findsOneWidget,
      );
    });

    testWidgets('retry re-attempts bootstrap execution', (tester) async {
      final previousDebugPrint = debugPrint;
      debugPrint = (_, {wrapWidth}) {};
      addTearDown(() => debugPrint = previousDebugPrint);

      Widget? renderedApp;
      var attempts = 0;

      await bootstrap(
        then: () => const Text('App Started'),
        initializeStorage: () async {
          attempts++;
          if (attempts == 1) {
            throw Exception('Temporary storage error');
          }
        },
        appRunner: (widget) {
          renderedApp = widget;
        },
      );

      expect(attempts, equals(1));
      expect(renderedApp, isA<StartupErrorApp>());

      await tester.pumpWidget(renderedApp!);
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(attempts, equals(2));
      expect(renderedApp, isA<Text>());
    });

    test('rapid successive calls to configureDependencies re-register without collision', () async {
      await configureDependencies(Environment.dev);
      await configureDependencies(Environment.dev);
      expect(getIt.isRegistered<EnLogger>(), isTrue);
    });

    test(
      'resolves all presentation BLoCs and Cubits without missing dependencies',
      () async {
        ensureHydratedStorage();
        await configureDependencies(Environment.dev);

        expect(getIt<PokedexBloc>(), isA<PokedexBloc>());
        expect(getIt<HomeBloc>(), isA<HomeBloc>());
        expect(getIt<PokemonDetailBloc>(), isA<PokemonDetailBloc>());
        expect(getIt<FavoritesCubit>(), isA<FavoritesCubit>());
        expect(getIt<PreferencesCubit>(), isA<PreferencesCubit>());
        expect(getIt<RecentHistoryCubit>(), isA<RecentHistoryCubit>());
        expect(getIt<TeamsCubit>(), isA<TeamsCubit>());
      },
    );

    test(
      'Environment.dev configures MockPokemonRepository for dev flavor',
      () async {
        ensureHydratedStorage();
        await configureDependencies(Environment.dev);
        expect(getIt<IPokemonRepository>(), isA<MockPokemonRepository>());
      },
    );

    test(
      'Environment.prod configures PokemonRepositoryImpl for prod flavor',
      () async {
        ensureHydratedStorage();
        await configureDependencies(Environment.prod);
        expect(getIt<IPokemonRepository>(), isA<PokemonRepositoryImpl>());
      },
    );

    test(
      'bootstrap registers the repository resolved from the flavor',
      () async {
        ensureHydratedStorage();
        await bootstrap(
          then: () => const Text('App Started'),
          initializeStorage: () async {},
          appRunner: (_) {},
        );
        expect(getIt<IPokemonRepository>(), isA<IPokemonRepository>());
      },
    );

    test(
      'concurrent bootstrap calls are ignored while one is running',
      () async {
        var attempts = 0;
        final gate = Completer<void>();

        final first = bootstrap(
          then: () => const Text('App Started'),
          initializeStorage: () async {
            attempts++;
            await gate.future;
          },
          appRunner: (_) {},
        );

        // A second Retry tap while the first attempt is still running.
        await bootstrap(
          then: () => const Text('App Started'),
          initializeStorage: () async {
            attempts++;
          },
          appRunner: (_) {},
        );
        expect(attempts, 1);

        gate.complete();
        await first;
        expect(attempts, 1);
      },
    );

    test('logs the startup error with the stack trace in debug mode', () async {
      await getIt.reset();
      final logger = _MockEnLogger();
      getIt.registerSingleton<EnLogger>(logger);
      final failure = Exception('storage unavailable');

      await bootstrap(
        then: () => const Text('App Started'),
        initializeStorage: () async => throw failure,
        appRunner: (_) {},
      );

      verify(
        () => logger.error(
          'Startup failed',
          prefix: any(named: 'prefix'),
          error: failure,
          stackTrace: any(named: 'stackTrace'),
        ),
      ).called(1);
    });

    test(
      'configureDependencies registers an observer that logs bloc errors',
      () async {
        await configureDependencies(Environment.dev);
        final messages = <String>[];
        getIt<EnLogger>().addHandler(_CapturingHandler(messages));

        // A storage whose writes always fail mimics a failing device disk:
        // the HydratedBloc persistence errors must reach the observer
        // instead of being silently dropped.
        HydratedBloc.storage = _FailingWriteStorage();
        addTearDown(() {
          HydratedBloc.storage = InMemoryHydratedStorage();
        });

        getIt<PreferencesCubit>().setThemeMode(ThemeMode.dark);
        await pumpEventQueue();

        expect(messages, contains('PreferencesCubit reported an error'));
      },
    );

    test('getIt.reset closes all registered lazySingleton cubits', () async {
      ensureHydratedStorage();
      await configureDependencies(Environment.dev);

      final cubits = <BlocBase<Object?>>[
        getIt<LanguageCubit>(),
        getIt<FavoritesCubit>(),
        getIt<RecentHistoryCubit>(),
        getIt<TeamsCubit>(),
        getIt<ComparisonCubit>(),
        getIt<PreferencesCubit>(),
      ];

      await getIt.reset();

      for (final cubit in cubits) {
        expect(cubit.isClosed, isTrue, reason: '${cubit.runtimeType}');
      }
    });
  });
}

class _MockEnLogger extends Mock implements EnLogger {}

/// Captures log messages so tests can assert what the app logged.
class _CapturingHandler extends EnLoggerHandler {
  _CapturingHandler(this.messages);

  final List<String> messages;

  @override
  void write(
    String message, {
    required Severity severity,
    required DateTime timestamp,
    required String eventId,
    required Map<String, dynamic> tags,
    required int sequenceNumber,
    String? prefix,
    Object? error,
    StackTrace? stackTrace,
    List<EnLoggerData>? data,
    String? isolateName,
    String? callerInfo,
  }) {
    messages.add(message);
  }
}

/// A [Storage] whose writes always fail, mimicking a disk error.
class _FailingWriteStorage implements Storage {
  @override
  dynamic read(String key) => null;

  @override
  Future<void> write(String key, dynamic value) async =>
      throw Exception('disk write failed');

  @override
  Future<void> delete(String key) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<void> close() async {}
}
